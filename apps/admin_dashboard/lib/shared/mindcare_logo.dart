import 'package:flutter/material.dart';

/// MindCare heart-smile mark and wordmark used across the admin screens.
class MindCareLogo extends StatelessWidget {
  const MindCareLogo({
    super.key,
    this.iconSize = 36,
    this.fontSize = 22,
  });

  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Image.asset(
        'assets/images/mindcare_logo.png',
        width: iconSize + 10 + fontSize * 5,
        fit: BoxFit.contain,
        semanticLabel: 'MindCare',
      ),
    );
  }
}
