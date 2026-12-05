import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadPreviewFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final fonts = FontLoader('Geist')
      ..addFont(rootBundle.load('assets/fonts/Geist-Regular.ttf'));
    await fonts.load();
    final mono = FontLoader('Geist Mono')
      ..addFont(rootBundle.load('assets/fonts/GeistMono-Regular.ttf'));
    await mono.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
}

// Optional local PNGs use the same production widgets and only synthetic holdings.
Future<void> capture(WidgetTester tester, String name) async {
  const dir = String.fromEnvironment('SURE_PREVIEW_DIR');
  if (dir.isEmpty) return;
  await tester.runAsync(() async {
    final boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const Key('frame')));
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
