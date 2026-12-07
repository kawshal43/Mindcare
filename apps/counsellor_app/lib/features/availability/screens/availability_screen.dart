import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';
import '../../../shared/session_format.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../widgets/counsellor_account_settings.dart';

class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({
    super.key,
    required this.profile,
    required this.auth,
    required this.onManageSchedule,
    required this.onSignOut,
  });

  final UserProfile profile;
  final MindCareAuth? auth;
  final VoidCallback onManageSchedule;
  final Future<void> Function() onSignOut;

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  bool _isSigningOut = false;
  bool _isSaving = false;
  bool _hoursChanged = false;
  late int _startMinutes;
  late int _endMinutes;
  bool? _expectedDuty;
  int? _expectedStart;
  int? _expectedEnd;
  bool _savingHours = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _startMinutes = widget.profile.workingStartMinutes;
    _endMinutes = widget.profile.workingEndMinutes;
  }

  bool _matchesExpected() {
    return _expectedDuty != null &&
        widget.profile.isOnDuty == _expectedDuty &&
        widget.profile.workingStartMinutes == _expectedStart &&
        widget.profile.workingEndMinutes == _expectedEnd;
  }

  void _clearExpected() {
    if (_savingHours) {
      _hoursChanged = false;
      _startMinutes = widget.profile.workingStartMinutes;
      _endMinutes = widget.profile.workingEndMinutes;
    }
    _expectedDuty = null;
    _expectedStart = null;
    _expectedEnd = null;
    _savingHours = false;
  }

  @override
  void didUpdateWidget(covariant AvailabilityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_matchesExpected()) _clearExpected();
    if (!_hoursChanged) {
      _startMinutes = widget.profile.workingStartMinutes;
      _endMinutes = widget.profile.workingEndMinutes;
    }
  }

  Future<void> _chooseTime(bool isStart) async {
    final minutes = isStart ? _startMinutes : _endMinutes;
    int hour = minutes ~/ 60;
    if (hour > 23) hour = 23;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minutes % 60),
      helpText: isStart
          ? 'Working day starts in Sri Lanka'
          : 'Working day ends in Sri Lanka',
      initialEntryMode: TimePickerEntryMode.input,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (mounted && time != null) {
      setState(() {
        if (isStart) {
          _startMinutes = time.hour * 60 + time.minute;
        } else {
          _endMinutes = time.hour * 60 + time.minute;
        }
        _hoursChanged = true;
        _saveError = null;
      });
    }
  }

  Future<void> _save(
      {required bool duty,
      required int start,
      required int end,
      required bool savingHours}) async {
    final auth = widget.auth;
    if (_isSaving || _expectedDuty != null || auth == null) return;
    if (end - start < 30) {
      setState(() => _saveError =
          'Working hours must include at least one 30-minute session.');
      return;
    }
    setState(() {
      _isSaving = true;
      _expectedDuty = duty;
      _expectedStart = start;
      _expectedEnd = end;
      _savingHours = savingHours;
      _saveError = null;
    });
    try {
      await auth.updateAvailability(
        isOnDuty: duty,
        workingStartMinutes: start,
        workingEndMinutes: end,
      );
      if (mounted && _matchesExpected()) setState(_clearExpected);
    } catch (error) {
      if (mounted) {
        setState(() {
          _expectedDuty = null;
          _expectedStart = null;
          _expectedEnd = null;
          _savingHours = false;
          _saveError = error is StateError
              ? error.message.toString()
              : 'Could not save availability. Please retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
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
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final isBusy = _isSaving || _expectedDuty != null || _isSigningOut;
    final canSave = widget.auth != null && !isBusy;
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            label: 'YOUR WORKSPACE',
            title: 'Availability',
            subtitle: 'Keep your weekday session hours up to date.',
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.circular(24)),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.surface,
                  child: Icon(Icons.person_outline,
                      color: AppColors.textDark, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.displayName,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      const Text('Counsellor'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          CounsellorAccountSettings(
            profile: profile,
            auth: widget.auth,
            enabled: !isBusy,
          ),
          const SizedBox(height: 24),
          const Text('Support availability',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: profile.isOnDuty ? AppColors.green : AppColors.softBlue,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    profile.isOnDuty
                        ? 'Accepting new requests'
                        : 'New requests are paused',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('Requests use your saved weekday working hours.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: canSave
                      ? () => _save(
                            duty: !profile.isOnDuty,
                            start: profile.workingStartMinutes,
                            end: profile.workingEndMinutes,
                            savingHours: false,
                          )
                      : null,
                  child: Text(profile.isOnDuty ? 'ON DUTY' : 'OFF DUTY'),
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
                borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Working hours',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('Monday–Friday'),
                const SizedBox(height: 6),
                Text(
                    'Saved hours: ${formatCampusMinutes(profile.workingStartMinutes)}–${formatCampusMinutes(profile.workingEndMinutes)}'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                        onPressed: canSave ? () => _chooseTime(true) : null,
                        child: Text(
                            'Start: ${formatCampusMinutes(_startMinutes)}')),
                    OutlinedButton(
                        onPressed: canSave ? () => _chooseTime(false) : null,
                        child:
                            Text('End: ${formatCampusMinutes(_endMinutes)}')),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Sri Lanka time (UTC+05:30)',
                    style: TextStyle(color: AppColors.textMuted)),
                const SizedBox(height: 14),
                PillButton(
                  text: 'Save working hours',
                  onPressed: canSave
                      ? () => _save(
                          duty: profile.isOnDuty,
                          start: _startMinutes,
                          end: _endMinutes,
                          savingHours: true)
                      : null,
                ),
              ],
            ),
          ),
          if (widget.auth == null) ...[
            const SizedBox(height: 12),
            const Text('Availability updates are unavailable.'),
          ],
          if (_saveError != null) ...[
            const SizedBox(height: 12),
            Text(_saveError!,
                style: const TextStyle(color: AppColors.errorRed)),
          ],
          if (_isSaving || _expectedDuty != null) ...[
            const SizedBox(height: 12),
            Text(_isSaving
                ? 'Saving availability...'
                : 'Waiting for your profile to refresh.'),
          ],
          const SizedBox(height: 22),
          PillButton(
              text: 'Manage schedule', onPressed: widget.onManageSchedule),
          const SizedBox(height: 12),
          PillButton(
            text: _isSigningOut ? 'Signing out...' : 'Sign out',
            backgroundColor: AppColors.surface,
            textColor: AppColors.primaryBlue,
            onPressed: isBusy ? null : _signOut,
          ),
        ],
      ),
    );
  }
}
