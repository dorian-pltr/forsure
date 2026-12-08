import 'package:flutter/cupertino.dart' show CupertinoSliverRefreshControl;
import 'package:flutter/material.dart';

/// A refresh control in the scroll layout on Apple platforms, including when
/// the page is empty or shorter than the viewport.
class SureRefreshScrollView extends StatelessWidget {
  const SureRefreshScrollView({
    super.key,
    required this.onRefresh,
    required this.slivers,
    this.controller,
  });

  SureRefreshScrollView.list({
    super.key,
    required this.onRefresh,
    required List<Widget> children,
    required EdgeInsetsGeometry padding,
    this.controller,
  }) : slivers = [
          SliverPadding(
              padding: padding, sliver: SliverList.list(children: children)),
        ];

  final Future<void> Function() onRefresh;
  final List<Widget> slivers;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final apple = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    final scroll = CustomScrollView(
      controller: controller,
      physics: apple
          ? const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())
          : const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (apple) CupertinoSliverRefreshControl(onRefresh: onRefresh),
        ...slivers,
      ],
    );
    return apple
        ? scroll
        : RefreshIndicator(onRefresh: onRefresh, child: scroll);
  }
}
