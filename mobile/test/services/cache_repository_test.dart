import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/services/cache_repository.dart';

class _DelayedPersistence extends MemoryCachePersistence {
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> put(Map<String, dynamic> row) async {
    started.complete();
    await release.future;
    await super.put(row);
  }
}

void main() {
  group('CacheRepository', () {
    late MemoryCachePersistence persistence;
    late DateTime now;
    late CacheRepository repo;

    setUp(() {
      persistence = MemoryCachePersistence();
      now = DateTime(2026, 12, 6, 10, 0);
      repo = CacheRepository(
        persistence: persistence,
        clock: () => now,
      );
      repo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-1');
    });

    test('hydrates from L2 persistence on cold start and tracks freshness',
        () async {
      await repo.write(
        'budgets:month:2026-12',
        {'total': 2400},
        ttl: const Duration(minutes: 5),
        maxAge: const Duration(days: 2),
        tags: const [CacheTags.budgets],
      );

      // Simulate cold start with a fresh CacheRepository sharing L2 persistence
      final coldRepo = CacheRepository(
        persistence: persistence,
        clock: () => now,
      );
      coldRepo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-1');

      final freshSnap = await coldRepo.read('budgets:month:2026-12');
      expect(freshSnap, isNotNull);
      expect(freshSnap!.payload, {'total': 2400});
      expect(freshSnap.freshnessAt(now), CacheFreshness.fresh);

      // Advance past soft TTL -> stale (still displayable while revalidating)
      now = now.add(const Duration(minutes: 6));
      final staleSnap = await coldRepo.read('budgets:month:2026-12');
      expect(staleSnap, isNotNull);
      expect(staleSnap!.freshnessAt(now), CacheFreshness.stale);

      // Advance past hard TTL -> hidden unless allowExpired is true (offline)
      now = now.add(const Duration(days: 3));
      expect(await coldRepo.read('budgets:month:2026-12'), isNull);
      final offlineSnap =
          await coldRepo.read('budgets:month:2026-12', allowExpired: true);
      expect(offlineSnap, isNotNull);
      expect(offlineSnap!.freshnessAt(now), CacheFreshness.expired);
    });

    test('keeps new and previous default snapshots readable for 30 days', () async {
      await repo.write('new', 100, ttl: CacheTtls.accounts);
      await repo.write('legacy', 200,
          ttl: const Duration(minutes: 2), maxAge: const Duration(days: 7));
      final coldRepo = CacheRepository(persistence: persistence, clock: () => now);
      coldRepo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-1');

      now = now.add(const Duration(minutes: 4));
      final legacy = (await coldRepo.read('legacy'))!;
      expect(legacy.isFreshAt(now, currentTtl: CacheTtls.accounts), isTrue);
      expect(legacy.freshnessAt(now), CacheFreshness.stale);

      now = now.add(const Duration(days: 29));
      expect((await coldRepo.read('new'))?.payload, 100);
      expect((await coldRepo.read('legacy'))?.payload, 200);
      now = now.add(const Duration(days: 2));
      expect(await coldRepo.read('new'), isNull);
      expect(await coldRepo.read('legacy'), isNull);
      expect((await coldRepo.read('legacy', allowExpired: true))?.payload, 200);
    });

    test('deduplicates concurrent in-flight fetches for the same key',
        () async {
      var calls = 0;
      final completer = Completer<Object?>();

      final f1 = repo.fetchAndCache<int>(
        'investments:positions',
        fetcher: () {
          calls++;
          return completer.future;
        },
        decode: (json) => (json as Map)['count'] as int,
        ttl: const Duration(minutes: 5),
      );
      final f2 = repo.fetchAndCache<int>(
        'investments:positions',
        fetcher: () {
          calls++;
          return completer.future;
        },
        decode: (json) => (json as Map)['count'] as int,
        ttl: const Duration(minutes: 5),
      );

      completer.complete({'count': 4});
      final results = await Future.wait([f1, f2]);
      expect(results, [4, 4]);
      expect(calls, 1);

      // Subsequent read within TTL hits cache with 0 network calls
      final cached = await repo.fetchAndCache<int>(
        'investments:positions',
        fetcher: () async {
          calls++;
          return {'count': 99};
        },
        decode: (json) => (json as Map)['count'] as int,
        ttl: const Duration(minutes: 5),
      );
      expect(cached, 4);
      expect(calls, 1);
    });

    test('a late response cannot repopulate cache after an identity change',
        () async {
      final response = Completer<Object?>();
      final pending = repo.fetchAndCache<int>(
        'balance',
        forceRefresh: true,
        fetcher: () => response.future,
        decode: (payload) => payload as int,
        ttl: CacheTtls.accounts,
      );
      final rejected = expectLater(pending, throwsStateError);
      repo.setScope(baseUrl: 'https://other.example.test', userId: 'user-1');
      await repo.write('balance', 42, ttl: CacheTtls.accounts);
      response.complete(750);
      await rejected;
      expect((await repo.read('balance'))?.payload, 42);
      repo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-1');
      expect(await repo.read('balance'), isNull);
    });

    test('logout clears a disk write that was already in progress', () async {
      final disk = _DelayedPersistence();
      final cache = CacheRepository(persistence: disk);
      final write = cache.write('account', 99, ttl: CacheTtls.accounts);
      await disk.started.future;
      final logout = cache.clearAll();
      final reload = cache.read('account');
      disk.release.complete();
      await write;
      await logout;
      expect(await reload, isNull);
      expect(await CacheRepository(persistence: disk).read('account'), isNull);
    });

    test('soft-invalidates matching tags and notifies listeners', () async {
      await repo.write(
        'budgets:month:2026-12',
        {'ok': true},
        ttl: const Duration(minutes: 5),
        tags: const [CacheTags.budgets, CacheTags.transactions],
      );
      await repo.write(
        'ref:categories',
        ['Food'],
        ttl: const Duration(hours: 6),
        tags: const [CacheTags.references],
      );

      final notified = <Set<String>>[];
      repo.addInvalidationListener(notified.add);

      await repo.invalidateTags(const [CacheTags.transactions]);

      expect(notified.length, 1);
      expect(notified.first, contains(CacheTags.transactions));

      // Budgets entry is now stale but payload is still readable for SWR
      final budgetSnap = await repo.read('budgets:month:2026-12');
      expect(budgetSnap, isNotNull);
      expect(budgetSnap!.payload, {'ok': true});
      expect(budgetSnap.freshnessAt(now), CacheFreshness.stale);

      // Unrelated references entry remains fresh
      final catSnap = await repo.read('ref:categories');
      expect(catSnap, isNotNull);
      expect(catSnap!.freshnessAt(now), CacheFreshness.fresh);
    });

    test('isolates entries by (baseUrl, userId) scope and clears on logout',
        () async {
      await repo.write(
        'balance_sheet',
        {'net_worth': '1000'},
        ttl: const Duration(minutes: 2),
      );

      repo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-2');
      expect(await repo.read('balance_sheet'), isNull);

      repo.setScope(baseUrl: 'https://sure.example.com', userId: 'user-1');
      expect(await repo.read('balance_sheet'), isNotNull);

      await repo.clearAll();
      expect(await repo.read('balance_sheet'), isNull);
    });
  });
}
