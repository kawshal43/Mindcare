import 'package:flutter/material.dart';


class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.label,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.compact = false,
  });

  final String label;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool compact;

  double _getTitleSize(double screenWidth) {
    if (compact) {
      return 22;
    }
    if (screenWidth < 340) {
      return 24;
    }
    if (screenWidth < 380) {
      return 26;
    }
    return 30;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final titleSize = _getTitleSize(screenWidth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF1067FF),
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.7,
          ),
        ),
        SizedBox(height: compact ? 4 : 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: const Color(0xFF10233D),
                  fontSize: titleSize,
                  fontWeight: FontWeight.bold,
                  height: 1.15,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
        if (!compact && subtitle.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF687385),
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}
