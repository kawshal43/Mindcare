import 'package:flutter/material.dart';

// Centers page content on wide screens and scales side padding for small phones.
class ResponsivePage extends StatelessWidget {
  const ResponsivePage({
    super.key,
    required this.child,
    this.maxWidth = 680,
    this.topPadding = 24,
    this.bottomPadding = 24,
    this.centerVertically = false,
  });

  final Widget child;
  final double maxWidth;
  final double topPadding;
  final double bottomPadding;
  final bool centerVertically;

  static double horizontalPaddingFor(double screenWidth) {
    if (screenWidth < 360) {
      return 16;
    }
    if (screenWidth >= 600) {
      return 32;
    }
    return 24;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sidePadding = horizontalPaddingFor(constraints.maxWidth);
        final content = Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                sidePadding,
                topPadding,
                sidePadding,
                bottomPadding,
              ),
              child: child,
            ),
          ),
        );

        if (centerVertically) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(child: content),
            ),
          );
        }

        return SingleChildScrollView(child: content);
      },
    );
  }
}
