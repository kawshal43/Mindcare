import 'package:flutter/material.dart';

/// Profile settings preview. Preferences remain local until a backend is added.
class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  static const _blue = Color(0xFF1469FF);
  static const _ink = Color(0xFF14223B);
  static const _muted = Color(0xFF7C8798);
  static const _tile = Color(0xFFEAF0FF);
  bool _anonymousChat = true;
  bool _notifications = true;

  void _preview(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature will be available soon.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            children: [
              const Text('MY ACCOUNT',
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: _blue)),
              const SizedBox(height: 12),
              const Text('Profile & privacy',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text('Your wellbeing, your choices.',
                  style: TextStyle(fontSize: 12, color: _muted)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Replace with the student's photo once profiles are connected.
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: Color(0xFFE5DECF),
                      child: Icon(Icons.person, color: _ink, size: 38),
                    ),
                    SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dilini Rangika',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: _ink)),
                          SizedBox(height: 8),
                          Text('Open University Of Sri Lanka',
                              style: TextStyle(fontSize: 12, color: _muted)),
                          SizedBox(height: 8),
                          Text('Student ID: s92063555',
                              style: TextStyle(fontSize: 10, color: _muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Account settings',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _ink)),
                    ),
                    _setting(
                      title: 'Personal information',
                      subtitle: 'Edit your account details',
                      icon: Icons.person_outline,
                      onTap: () => _preview('Personal information'),
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Security',
                      subtitle: 'Protect your account',
                      icon: Icons.shield_outlined,
                      onTap: () => _preview('Security settings'),
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Anonymous chat',
                      subtitle: 'Hide my name in chat',
                      icon: Icons.lock_outline,
                      highlightedIcon: true,
                      value: _anonymousChat,
                      onChanged: (value) =>
                          setState(() => _anonymousChat = value),
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Notifications',
                      subtitle: 'Manage reminders',
                      icon: Icons.notifications_none_rounded,
                      value: _notifications,
                      onChanged: (value) =>
                          setState(() => _notifications = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _tile,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: _blue, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _anonymousChat
                            ? 'Your name stays hidden in chat. Safety concerns may need follow-up.'
                            : 'Your name is visible in chat. Safety concerns may need follow-up.',
                        style: const TextStyle(
                            fontSize: 12, height: 1.6, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _setting({
    required String title,
    required String subtitle,
    required IconData icon,
    VoidCallback? onTap,
    bool highlightedIcon = false,
    bool? value,
    ValueChanged<bool>? onChanged,
  }) {
    return Material(
      color: _tile,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap ?? () => onChanged!(!value!),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: highlightedIcon
                      ? const Color(0xFFFFB04F)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Icon(icon, color: highlightedIcon ? _ink : _blue, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _ink)),
                    const SizedBox(height: 7),
                    Text(subtitle,
                        style: const TextStyle(fontSize: 12, color: _muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (onChanged != null)
                Switch.adaptive(
                  value: value!,
                  onChanged: onChanged,
                  activeTrackColor: _blue,
                  activeThumbColor: Colors.white,
                )
              else
                const Icon(Icons.chevron_right, color: _blue, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
