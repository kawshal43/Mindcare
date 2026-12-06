import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../resources/student_resources_screen.dart';
import '../profile/student_profile_screen.dart';
import '../mood/student_mood_screen.dart';
import '../mood/journal_models.dart';
import '../mood/student_journal_screen.dart';
import '../support/student_support_screen.dart';
import '../breathing/student_breathing_screen.dart';
import '../support/student_emergency_support_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen(
      {super.key, this.auth, this.messaging, this.profile});

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final UserProfile? profile;

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  int _selectedTab = 0;
  bool _showBreathing = false;
  bool _showEmergencySupport = false;
  List<MoodEntry>? _sessionMoods;
  List<JournalEntry>? _sessionJournals;
  List<MoodEntry> get _moods => _sessionMoods ??= [];
  List<JournalEntry> get _journals => _sessionJournals ??= [];

  void _comingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              '$feature is currently unavailable. Please try again later.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFDADBD8))),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedTab,
          type: BottomNavigationBarType.fixed,
          backgroundColor: const Color(0xFFF1F0EC),
          selectedItemColor: const Color(0xFF1469FF),
          unselectedItemColor: const Color(0xFF555957),
          selectedFontSize: 10,
          unselectedFontSize: 10,
          elevation: 0,
          onTap: (index) {
            setState(() => _selectedTab = index);
          },
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.favorite_border), label: 'Mood'),
            BottomNavigationBarItem(
                icon: Icon(Icons.chat_bubble_outline), label: 'Chat'),
            BottomNavigationBarItem(
                icon: Icon(Icons.person_outline), label: 'Profile'),
          ],
        ),
      ),
      body: IndexedStack(
        index: _selectedTab,
        children: [
          if (_showBreathing)
            StudentBreathingScreen(
              active: _selectedTab == 0,
              onBack: () => setState(() => _showBreathing = false),
            )
          else if (_showEmergencySupport)
            StudentEmergencySupportScreen(
              onBack: () => setState(() => _showEmergencySupport = false),
              onOpenBreathing: () => setState(() => _showBreathing = true),
            )
          else
            _buildHome(context),
          StudentMoodScreen(entries: _moods, journals: _journals),
          StudentSupportScreen(
            key: ValueKey(widget.profile?.uid),
            messaging: widget.messaging,
            profile: widget.profile,
            active: _selectedTab == 2,
          ),
          StudentProfileScreen(auth: widget.auth, profile: widget.profile),
        ],
      ),
    );
  }

  Widget _buildHome(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 21,
                    backgroundColor: Color(0xFFE5DECF),
                    child:
                        Icon(Icons.person, color: Color(0xFF14223B), size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Good afternoon,',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFF555957))),
                        const SizedBox(height: 6),
                        Text(widget.profile?.displayName ?? 'Student',
                            style: const TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14223B))),
                      ],
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => _comingSoon(context, 'Notifications'),
                      icon: const Icon(Icons.notifications_none_rounded,
                          color: Color(0xFF1469FF)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                readOnly: true,
                onTap: () => _comingSoon(context, 'Search'),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'What do you need today?',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: Color(0xFF7C8798)),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon:
                      const Icon(Icons.search, color: Color(0xFF1469FF)),
                  suffixIcon: IconButton(
                    tooltip: 'Search filters',
                    onPressed: () => _comingSoon(context, 'Search filters'),
                    icon: const Icon(Icons.tune,
                        color: Color(0xFF7C8798), size: 21),
                  ),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Quick actions',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF14223B))),
                ),
              ),
              _AdaptiveCards(
                minWidth: 66,
                children: [
                  _quickAction(context, 'Mood', Icons.favorite_border,
                      const Color(0xFFFF5598)),
                  _quickAction(context, 'Chat', Icons.chat_bubble_outline,
                      const Color(0xFFFFB04F)),
                  _quickAction(context, 'Journal', Icons.menu_book_outlined,
                      const Color(0xFF7954FF)),
                  _quickAction(context, 'Resources', Icons.help_outline,
                      const Color(0xFFFF6A13)),
                ],
              ),
              const SizedBox(height: 22),
              _buildCheckInCard(),
              const SizedBox(height: 18),
              _sectionHeader(context, 'Recommended for you', 'View all'),
              _AdaptiveCards(
                minWidth: 138,
                children: [
                  _recommendation(
                      context,
                      'Counsellor support',
                      'Confidential chat',
                      Icons.support_agent,
                      const Color(0xFFFFB04F)),
                  _recommendation(context, 'Mindful breathing',
                      '2-minute reset', Icons.air, const Color(0xFF41F54E)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckInCard() {
    return LayoutBuilder(builder: (context, constraints) {
      final cardWidth = constraints.maxWidth;
      final scale = cardWidth / 518;
      final padding = 30 * scale;
      final useLargeTextLayout =
          MediaQuery.textScalerOf(context).scale(14) > 20;

      final illustration = Image.asset(
        'assets/images/check_in_support.png',
        fit: BoxFit.contain,
        alignment: Alignment.bottomRight,
        excludeFromSemantics: true,
        // Keep the text and support action usable if the asset cannot load.
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );

      final helpButton = FilledButton(
        onPressed: () => setState(() => _showEmergencySupport = true),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1469FF),
          minimumSize: const Size(0, 44),
          padding: EdgeInsets.symmetric(
            horizontal: 20 * scale,
            vertical: 16 * scale,
          ),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text('Need Help',
                  style: TextStyle(
                    color: const Color(0xFF1469FF),
                    fontSize: (20 * scale).clamp(14, 20),
                    fontWeight: FontWeight.w700,
                  )),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.arrow_forward, color: Color(0xFF1469FF), size: 24),
          ],
        ),
      );

      if (!useLargeTextLayout) {
        return Container(
          height: 333 * scale,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFF1469FF),
            borderRadius: BorderRadius.circular(32 * scale),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -12 * scale,
                bottom: 0,
                width: cardWidth * 0.69,
                height: cardWidth * 0.52,
                child: illustration,
              ),
              Positioned(
                left: padding,
                top: 18 * scale,
                right: padding,
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12 * scale),
                      decoration: const BoxDecoration(
                        color: Color(0xFF3A85FF),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.auto_awesome_outlined,
                          color: Colors.white, size: 24 * scale),
                    ),
                    SizedBox(width: 12 * scale),
                    Text('DAILY CHECK-IN',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14 * scale,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Positioned(
                left: padding,
                top: 82 * scale,
                child: Text('Are you\nokay?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 48 * scale,
                        height: 1,
                        fontWeight: FontWeight.w700)),
              ),
              Positioned(
                left: padding,
                top: 202 * scale,
                child: Text('How are you\nfeeling today?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 21 * scale,
                        height: 1.2)),
              ),
              Positioned(
                left: padding,
                bottom: 32 * scale,
                child: Text('2-minute check-in',
                    style:
                        TextStyle(color: Colors.white, fontSize: 18 * scale)),
              ),
              Positioned(
                right: padding,
                bottom: 30 * scale,
                width: cardWidth * 0.42,
                child: helpButton,
              ),
            ],
          ),
        );
      }

      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1469FF),
          borderRadius: BorderRadius.circular(32),
        ),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: const BoxDecoration(
                            color: Color(0xFF3A85FF), shape: BoxShape.circle),
                        child: const Icon(Icons.auto_awesome_outlined,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('DAILY CHECK-IN',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  SizedBox(height: 20 * scale),
                  FractionallySizedBox(
                    widthFactor: useLargeTextLayout ? 1 : 0.52,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Are you\nokay?',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: (48 * scale).clamp(28, 48),
                                height: 1,
                                fontWeight: FontWeight.w700)),
                        SizedBox(height: 26 * scale),
                        Text('How are you\nfeeling today?',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: (21 * scale).clamp(14, 21),
                                height: 1.2)),
                      ],
                    ),
                  ),
                  if (useLargeTextLayout)
                    SizedBox(
                        height: 180,
                        width: double.infinity,
                        child: illustration),
                  SizedBox(height: 20 * scale),
                  if (useLargeTextLayout) ...[
                    const Text('2-minute check-in',
                        style: TextStyle(color: Colors.white, fontSize: 14)),
                    const SizedBox(height: 16),
                    SizedBox(width: double.infinity, child: helpButton),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('2-minute check-in',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (18 * scale).clamp(11, 18))),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: helpButton),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _sectionHeader(BuildContext context, String title, String action) {
    return Row(
      children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF14223B)))),
        TextButton(
          onPressed: () => _comingSoon(
              context, action == 'View all' ? 'Recommendations' : action),
          style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1469FF),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 40)),
          child: Text(action,
              style: const TextStyle(
                  color: Color(0xFF1469FF),
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Expanded _quickAction(
      BuildContext context, String label, IconData icon, Color color) {
    return Expanded(
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (label == 'Mood') {
              setState(() => _selectedTab = 1);
            } else if (label == 'Chat') {
              setState(() => _selectedTab = 2);
            } else if (label == 'Journal') {
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (context) => StudentJournalScreen(
                  journals: _journals,
                  entries: _moods,
                ),
              ));
            } else if (label == 'Resources') {
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (context) => const StudentResourcesScreen(),
              ));
            } else {
              _comingSoon(context, label);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 13),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, color: color, size: 23),
                ),
                const SizedBox(height: 10),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Expanded _recommendation(BuildContext context, String title, String subtitle,
      IconData icon, Color color) {
    return Expanded(
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (title == 'Counsellor support') {
              setState(() => _selectedTab = 2);
            } else if (title == 'Mindful breathing') {
              setState(() => _showBreathing = true);
            } else {
              _comingSoon(context, title);
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(7)),
                  child: Icon(icon, size: 23, color: const Color(0xFF44614D)),
                ),
                const SizedBox(height: 8),
                Text(title,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF14223B))),
                const SizedBox(height: 8),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF60756C))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdaptiveCards extends StatelessWidget {
  const _AdaptiveCards({required this.minWidth, required this.children});
  final double minWidth;
  final List<Expanded> children;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = ((constraints.maxWidth + 12) / (minWidth * scale + 12))
          .floor()
          .clamp(1, children.length);
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: children
              .map((item) => SizedBox(width: width, child: item.child))
              .toList());
    });
  }
}
