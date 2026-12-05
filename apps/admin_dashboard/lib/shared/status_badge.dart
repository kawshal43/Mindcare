import 'package:flutter/material.dart';

import '../app/admin_theme.dart';
import 'admin_models.dart';

/// Green or red rounded status pill used in user and counsellor tables.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
  });

  final AccountStatus status;

  @override
  Widget build(BuildContext context) {
    final isActive = status == AccountStatus.active;
    final backgroundColor =
        isActive ? AdminTheme.statusActive : AdminTheme.statusDisabled;
    final label = isActive ? 'Active' : 'Disabled';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Simple initials avatar used for mock admin and counsellor profiles.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.radius = 18,
    this.backgroundColor = const Color(0xFFE2E8F0),
  });

  final String name;
  final double radius;
  final Color backgroundColor;

  String _getInitials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final letters = <String>[];
    for (final part in parts) {
      final cleaned = part.replaceAll('.', '');
      if (cleaned.isEmpty || cleaned.toLowerCase() == 'dr') {
        continue;
      }
      letters.add(cleaned[0].toUpperCase());
      if (letters.length == 2) {
        break;
      }
    }
    if (letters.isEmpty) {
      return 'MC';
    }
    return letters.join();
  }

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Text(
        _getInitials(name),
        style: TextStyle(
          color: AdminTheme.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.65,
        ),
      ),
    );
  }
}
