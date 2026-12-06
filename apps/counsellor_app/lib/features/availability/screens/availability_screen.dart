import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/status_badge.dart';

class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({
    super.key,
    required this.isOnDuty,
    required this.onToggleDuty,
    required this.onManageSchedule,
    required this.onSignOut,
  });

  final bool isOnDuty;
  final VoidCallback onToggleDuty;
  final VoidCallback onManageSchedule;
  final Future<void> Function() onSignOut;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  bool _isSigningOut = false;

  Future<void> _signOut() async {
    if (_isSigningOut) {
      return;
    }
    setState(() {
      _isSigningOut = true;
    });
    try {
      await widget.onSignOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not sign out. Please try again.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Color statusCardColor = AppColors.green;
    String statusTitle = 'Available for sessions';
    String statusSubtitle = 'Students can request a time slot.';
    String pillText = 'ON DUTY';

    if (!widget.isOnDuty) {
      statusCardColor = AppColors.softBlue;
      statusTitle = 'Currently unavailable';
      statusSubtitle = 'New session requests are paused.';
      pillText = 'OFF DUTY';
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'YOUR WORKSPACE',
            title: 'Availability',
            subtitle: 'Make your support hours easy to find.',
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              children: [
                CodeAvatar(
                  code: MockCounsellorData.profileInitials,
                  backgroundColor: AppColors.surface,
                  size: 66,
                  fontSize: 16,
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MockCounsellorData.profileFullName,
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        MockCounsellorData.profileRole,
                        style: TextStyle(
                          color: AppColors.textDark,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 10),
                      StatusBadge(
                        text: 'VERIFIED',
                        backgroundColor: AppColors.surface,
                        textColor: AppColors.textDark,
                        horizontalPadding: 28,
                        verticalPadding: 8,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Support availability',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: statusCardColor,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        statusTitle,
                        style: const TextStyle(
                          color: AppColors.textDark,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        onTap: widget.onToggleDuty,
                        borderRadius: BorderRadius.circular(999),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 9,
                          ),
                          child: Text(
                            pillText,
                            style: const TextStyle(
                              color: AppColors.textDark,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: const BoxDecoration(
                        color: AppColors.textDark,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        statusSubtitle,
                        style: const TextStyle(
                          color: AppColors.textDark,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      color: AppColors.primaryBlue,
                      size: 24,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Working hours',
                      style: TextStyle(
                        color: AppColors.textDark,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 18),
                Text(
                  MockCounsellorData.workingDays,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  MockCounsellorData.workingHours,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 15,
                  ),
                ),
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    MockCounsellorData.timeZoneLabel,
                    style: TextStyle(
                      color: AppColors.primaryBlue,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          PillButton(
            text: 'Manage schedule',
            height: 52,
            onPressed: widget.onManageSchedule,
          ),
          const SizedBox(height: 12),
          PillButton(
            text: _isSigningOut ? 'Signing out...' : 'Sign out',
            backgroundColor: AppColors.surface,
            textColor: AppColors.primaryBlue,
            height: 50,
            onPressed: _isSigningOut ? null : _signOut,
          ),
        ],
      ),
    );
  }
}
