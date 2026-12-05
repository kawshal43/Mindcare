import 'package:flutter/material.dart';

class StudentMoodScreen extends StatefulWidget {
  const StudentMoodScreen({super.key});

  @override
  State<StudentMoodScreen> createState() => _StudentMoodScreenState();
}

class _StudentMoodScreenState extends State<StudentMoodScreen> {
  static const _blue = Color(0xFF1469FF);
  static const _ink = Color(0xFF14223B);
  static const _muted = Color(0xFF7C8798);
  static const _moods = [
    ('Very low', Icons.sentiment_very_dissatisfied, Color(0xFF7954FF)),
    ('Low', Icons.sentiment_dissatisfied, Color(0xFFFF5598)),
    ('Okay', Icons.sentiment_neutral, Color(0xFFFFB04F)),
    ('Good', Icons.sentiment_satisfied_alt, Color(0xFF41F54E)),
    ('Great', Icons.sentiment_very_satisfied, Color(0xFFFF6A13)),
  ];
  final _reflection = TextEditingController();
  final List<({DateTime date, int mood, String reflection})> _entries = [];
  int _selectedMood = 3;

  @override
  void dispose() {
    _reflection.dispose();
    super.dispose();
  }

  void _save() {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    setState(() {
      _entries.removeWhere((entry) => DateUtils.isSameDay(entry.date, now));
      _entries.insert(0, (
        date: now,
        mood: _selectedMood,
        reflection: _reflection.text.trim()
      ));
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text("Today's mood saved for this session."),
    ));
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: 0.65,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const Text('Your mood history',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text('Entries are kept for this session only.',
                  style: TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 20),
              if (_entries.isEmpty)
                const Text('Save your first mood to see it here.')
              else
                for (final entry in _entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(_moods[entry.mood].$2,
                            color: _moods[entry.mood].$3, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_moods[entry.mood].$1,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              Text(MaterialLocalizations.of(context)
                                  .formatMediumDate(entry.date)),
                              if (entry.reflection.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(entry.reflection),
                              ],
                            ],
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

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            children: [
              const Text('DAILY CHECK-IN',
                  style: TextStyle(
                      fontSize: 10, color: _blue, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              const Text('How are you feeling?',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      letterSpacing: -0.5)),
              const SizedBox(height: 10),
              const Text('Every feeling matters.',
                  style: TextStyle(fontSize: 12, color: _muted)),
              const SizedBox(height: 22),
              _card(Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose your mood today',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _ink)),
                  const SizedBox(height: 16),
                  LayoutBuilder(builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(12) / 12;
                    final columns =
                        ((constraints.maxWidth + 8) / (48 * scale + 8))
                            .floor()
                            .clamp(1, 5);
                    final width =
                        (constraints.maxWidth - 8 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(_moods.length, (index) {
                        final mood = _moods[index];
                        final selected = index == _selectedMood;
                        return SizedBox(
                          width: width,
                          child: Semantics(
                            selected: selected,
                            button: true,
                            label: mood.$1,
                            child: Material(
                              color: mood.$3,
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _selectedMood = index),
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 84),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 3, vertical: 12),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? const Color(0xFFB9C9DD)
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(mood.$2, size: 24, color: _ink),
                                      const SizedBox(height: 8),
                                      Text(mood.$1,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: index == 0
                                                  ? Colors.white
                                                  : _ink)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  }),
                  const SizedBox(height: 18),
                  Text('Selected · ${_moods[_selectedMood].$1}',
                      style: const TextStyle(
                          color: _blue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                ],
              )),
              const SizedBox(height: 16),
              _card(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 6),
                  const Text('Add a reflection',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: _ink)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reflection,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 13, color: _ink),
                    decoration: InputDecoration(
                      hintText: "What's on your mind? (Optional)",
                      hintStyle: const TextStyle(fontSize: 13, color: _muted),
                      contentPadding: const EdgeInsets.all(16),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(17)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(17),
                        borderSide: const BorderSide(color: Color(0xFFEBF0FA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(17),
                        borderSide: const BorderSide(color: _blue),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF0FF),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.shield_outlined, color: _blue, size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                              'Your mood and reflection are private. Share only what feels comfortable.',
                              style: TextStyle(
                                  fontSize: 12, height: 1.6, color: _muted)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              )),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _showHistory,
                  style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      padding: const EdgeInsets.symmetric(horizontal: 2)),
                  child: const Text('Check Your Mood History',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
              ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: const Text("Save today's mood",
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
