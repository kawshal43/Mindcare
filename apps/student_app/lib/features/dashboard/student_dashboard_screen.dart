import 'package:flutter/material.dart';
import '../resources/student_resources_screen.dart';
import '../profile/student_profile_screen.dart';
import '../mood/student_mood_screen.dart';
import '../mood/journal_models.dart';
import '../mood/student_journal_screen.dart';
import '../support/student_support_screen.dart';
import '../breathing/student_breathing_screen.dart';
import '../support/student_emergency_support_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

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
          const StudentSupportScreen(),
          const StudentProfileScreen(),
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Good afternoon,',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFF555957))),
                        SizedBox(height: 6),
                        Text('Dilini Rangika',
                            style: TextStyle(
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
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: const Color(0xFF1469FF),
                    borderRadius: BorderRadius.circular(24)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _checkInIcon(Icons.auto_awesome),
                        const SizedBox(width: 8),
                        const Expanded(
                            child: Text('DAILY CHECK-IN',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white))),
                        _checkInIcon(Icons.access_time),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('A moment for you',
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white)),
                              SizedBox(height: 10),
                              Text('How are you feeling today?',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.white)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Image.asset(
                          'assets/images/talking.png',
                          width: 60,
                          height: 68,
                          fit: BoxFit.contain,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        const Text('2-minute check-in',
                            style:
                                TextStyle(fontSize: 11, color: Colors.white)),
                        FilledButton(
                          onPressed: () =>
                              setState(() => _showEmergencySupport = true),
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF1469FF),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              minimumSize: const Size(0, 44)),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                  child: Text('Need Help',
                                      style: TextStyle(
                                          color: Color(0xFF1469FF),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700))),
                              SizedBox(width: 12),
                              Icon(Icons.arrow_forward, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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

  Widget _checkInIcon(IconData icon) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration:
          const BoxDecoration(color: Color(0xFF3A85FF), shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: 19),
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
