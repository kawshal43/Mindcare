import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import 'student_mood_history_screen.dart';

/// Private daily check-in for the active student.
///
/// [MoodScore] maps Very low through Great to scores 1 through 5. The
/// callable saves the score and optional reflection for the signed-in
/// student, and Firestore restricts reads to that student.
class StudentMoodScreen extends StatefulWidget {
  const StudentMoodScreen(
      {super.key, this.entries, this.journals, this.wellbeing, this.uid});

  final List<MoodEntry>? entries;
  final List<JournalEntry>? journals;
  final StudentWellbeing? wellbeing;
  final String? uid;

  @override
  State<StudentMoodScreen> createState() => _StudentMoodScreenState();
}

class _StudentMoodScreenState extends State<StudentMoodScreen> {
  static const _moodStyles = {
    MoodScore.veryLow: (Icons.sentiment_very_dissatisfied, Color(0xFF7954FF)),
    MoodScore.low: (Icons.sentiment_dissatisfied, Color(0xFFFF5598)),
    MoodScore.okay: (Icons.sentiment_neutral, Color(0xFFFFB04F)),
    MoodScore.good: (Icons.sentiment_satisfied_alt, Color(0xFF40CA49)),
    MoodScore.great: (Icons.sentiment_very_satisfied, Color(0xFFFF6A13)),
  };
  static const _maxReflectionLength = 2000;
  final _reflection = TextEditingController();
  final List<MoodEntry> _localEntries = [];
  List<MoodEntry> get _entries => widget.entries ?? _localEntries;
  MoodScore _selectedMood = MoodScore.good;
  String? _reflectionError;
  bool _saving = false;

  @override
  void dispose() {
    _reflection.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final mood = _selectedMood.index;
    final reflection = _reflection.text.trim();
    // Match the callable's UTF-16 limit, including for emoji.
    if (reflection.length > _maxReflectionLength) {
      setState(() {
        _reflectionError = 'Keep your reflection to 2,000 characters or fewer.';
      });
      return;
    }
    setState(() => _saving = true);
    try {
      final wellbeing = widget.wellbeing;
      if (wellbeing != null) {
        await wellbeing.saveMood(mood, reflection);
      } else {
        final day = campusDay(DateTime.now());
        _entries.removeWhere((entry) => DateUtils.isSameDay(entry.date, day));
        _entries.insert(0, (date: day, mood: mood, reflection: reflection));
      }
      if (!mounted) return;
      _reflection.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Today's mood recorded."),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not save your mood. Check your connection and tap Save again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _historyVisible = false;
  List<JournalEntry>? _sessionJournals;
  List<JournalEntry> get _journals =>
      widget.journals ?? (_sessionJournals ??= []);

  void _showHistory() => setState(() => _historyVisible = true);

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
    if (_historyVisible) {
      return StudentMoodHistoryScreen(
        entries: _entries,
        journals: _journals,
        wellbeing: widget.wellbeing,
        uid: widget.uid,
        onBack: () => setState(() => _historyVisible = false),
      );
    }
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
                      fontSize: 10,
                      color: Color(0xFF1469FF),
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              const Text('How are you feeling?',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF14223B),
                      letterSpacing: -0.5)),
              const SizedBox(height: 10),
              const Text('Saving again replaces your check-in for today.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7C8798))),
              const SizedBox(height: 22),
              _card(Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose your mood today',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF14223B))),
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
                      children: MoodScore.values.map((mood) {
                        final (icon, color) = _moodStyles[mood]!;
                        final selected = mood == _selectedMood;
                        return SizedBox(
                          width: width,
                          child: Semantics(
                            selected: selected,
                            button: true,
                            enabled: !_saving,
                            label: '${mood.label}, ${mood.score} out of 5',
                            child: Material(
                              color: color,
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _saving
                                    ? null
                                    : () =>
                                        setState(() => _selectedMood = mood),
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
                                      Icon(icon, size: 24, color: Colors.white),
                                      const SizedBox(height: 8),
                                      ExcludeSemantics(
                                        child: Text(mood.label,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  }),
                  const SizedBox(height: 18),
                  Text('Selected · ${_selectedMood.label}',
                      style: const TextStyle(
                          color: Color(0xFF1469FF),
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
                          color: Color(0xFF14223B))),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _reflection,
                    enabled: !_saving,
                    maxLength: _maxReflectionLength,
                    minLines: 3,
                    maxLines: 6,
                    onChanged: (_) {
                      if (_reflectionError != null) {
                        setState(() => _reflectionError = null);
                      }
                    },
                    textCapitalization: TextCapitalization.sentences,
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFF14223B)),
                    decoration: InputDecoration(
                      labelText: 'Reflection (optional)',
                      hintText: "What's on your mind?",
                      errorText: _reflectionError,
                      errorMaxLines: 2,
                      hintStyle: const TextStyle(
                          fontSize: 13, color: Color(0xFF7C8798)),
                      contentPadding: const EdgeInsets.all(16),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(17)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(17),
                        borderSide: const BorderSide(color: Color(0xFFEBF0FA)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(17),
                        borderSide: const BorderSide(color: Color(0xFF1469FF)),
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
                        Icon(Icons.shield_outlined,
                            color: Color(0xFF1469FF), size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                              'Your mood and reflection are private. Share only what feels comfortable.',
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: Color(0xFF7C8798))),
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
                      foregroundColor: const Color(0xFF1469FF),
                      padding: const EdgeInsets.symmetric(horizontal: 2)),
                  child: const Text('Check Your Mood History',
                      style: TextStyle(
                          color: Color(0xFF1469FF),
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ),
              ),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  backgroundColor: const Color(0xFF1469FF),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: const Text("Save today's mood",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
