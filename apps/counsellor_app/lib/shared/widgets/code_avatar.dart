import 'package:flutter/material.dart';

class CodeAvatar extends StatelessWidget {
  const CodeAvatar({
    super.key,
    required this.code,
    this.backgroundColor = const Color(0xFFEAF1FF),
    this.textColor = const Color(0xFF10233D),
    this.size = 48,
    this.fontSize = 14,
  });

  final String code;
  final Color backgroundColor;
  final Color textColor;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      child: Text(
        code,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
