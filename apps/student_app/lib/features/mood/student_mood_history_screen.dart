import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import 'student_journal_screen.dart';
import 'journal_models.dart';
export 'journal_models.dart';

/// Shows the student's own check-ins, private reflections, and journal notes.
///
/// The chart uses [MoodScore] values from 1 (Very low) to 5 (Great).
class StudentMoodHistoryScreen extends StatefulWidget {
  const StudentMoodHistoryScreen({
    super.key,
    required this.entries,
    required this.journals,
    required this.onBack,
    this.wellbeing,
    this.uid,
  });

  final List<MoodEntry> entries;
  final List<JournalEntry> journals;
  final VoidCallback onBack;
  final StudentWellbeing? wellbeing;
  final String? uid;

  @override
  State<StudentMoodHistoryScreen> createState() =>
      _StudentMoodHistoryScreenState();
}

class _StudentMoodHistoryScreenState extends State<StudentMoodHistoryScreen> {
  bool _viewAll = false;
  Stream<List<MoodEntry>>? _moods;
  Stream<List<JournalEntry>>? _journals;

  @override
  void initState() {
    super.initState();
    final uid = widget.uid;
    if (uid != null) {
      _moods = widget.wellbeing?.watchMoods(uid);
      _journals = widget.wellbeing?.watchJournals(uid);
    }
  }

  List<JournalEntry> _journalEntries(
          List<MoodEntry> moods, List<JournalEntry> journals) =>
      [
        ...journals,
        for (final entry in moods)
          if (entry.reflection.isNotEmpty)
            (
              id: null,
              date: entry.date,
              title: 'Daily reflection',
              body: entry.reflection,
              mood: entry.mood
            ),
      ]..sort((a, b) => b.date.compareTo(a.date));

  Future<void> _addJournal(List<MoodEntry> moods) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => StudentJournalScreen(
        journals: widget.journals,
        entries: moods,
        wellbeing: widget.wellbeing,
        uid: widget.uid,
      ),
    ));
    if (mounted) setState(() {});
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MoodEntry>>(
      stream: _moods,
      builder: (context, moods) => StreamBuilder<List<JournalEntry>>(
        stream: _journals,
        builder: (context, journals) {
          if (moods.hasError || journals.hasError) {
            return _historyStatus(
                'Could not load your history. Check your connection, then go back and reopen Mood history.');
          }
          if (moods.connectionState == ConnectionState.waiting ||
              journals.connectionState == ConnectionState.waiting) {
            return _historyStatus('Loading your history…');
          }
          return _buildHistory(context, moods.data ?? widget.entries,
              journals.data ?? widget.journals);
        },
      ),
    );
  }

  Widget _historyStatus(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(message, textAlign: TextAlign.center),
          ),
          TextButton(onPressed: widget.onBack, child: const Text('Back')),
        ],
      ),
    );
  }

  Widget _buildHistory(
      BuildContext context, List<MoodEntry> moods, List<JournalEntry> entries) {
    final now = campusDay(DateTime.now());
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final values = List<int?>.generate(7, (index) {
      final matches = moods.where((entry) =>
          DateUtils.isSameDay(entry.date, monday.add(Duration(days: index))));
      return matches.isEmpty
          ? null
          : MoodScore.values[matches.first.mood].score;
    });
    final recorded = values.whereType<int>().toList();
    final average = recorded.isEmpty
        ? '—'
        : (recorded.reduce((a, b) => a + b) / recorded.length)
            .toStringAsFixed(1);
    final today = moods.where((entry) => DateUtils.isSameDay(entry.date, now));
    final todayMood = today.isEmpty ? null : MoodScore.values[today.first.mood];
    final journals = _journalEntries(moods, entries);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) widget.onBack();
      },
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              children: [
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back, size: 20),
                        label: const Text('Back'),
                        style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF14223B),
                            padding: EdgeInsets.zero))),
                const Text('Mood history',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF14223B))),
                const SizedBox(height: 18),
                _card(Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Text('This week',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF14223B))),
                            Text('1 · Very low      5 · Great',
                                style: TextStyle(
                                    fontSize: 10, color: Color(0xFF7C8798))),
                          ]),
                      const SizedBox(height: 20),
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(7, (index) {
                            final value = values[index];
                            const days = [
                              'Mon',
                              'Tue',
                              'Wed',
                              'Thu',
                              'Fri',
                              'Sat',
                              'Sun'
                            ];
                            return Expanded(
                                child: Semantics(
                              label:
                                  '${days[index]}: ${value == null ? "No check-in" : "$value out of 5"}',
                              child: Column(children: [
                                SizedBox(
                                    height: 120,
                                    child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Text(value?.toString() ?? '—',
                                              style: const TextStyle(
                                                  fontSize: 10,
                                                  color: Color(0xFF14223B))),
                                          const SizedBox(height: 6),
                                          FractionallySizedBox(
                                              widthFactor: 0.5,
                                              child: Container(
                                                  height: value == null
                                                      ? 4
                                                      : value * 17.0,
                                                  decoration: BoxDecoration(
                                                      color: value == null
                                                          ? const Color(
                                                              0xFFEAF0FF)
                                                          : index ==
                                                                  now.weekday -
                                                                      1
                                                              ? const Color(
                                                                  0xFF1469FF)
                                                              : const Color(
                                                                  0xFF7954FF),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              7)))),
                                        ])),
                                const SizedBox(height: 8),
                                Text(days[index],
                                    style: const TextStyle(
                                        fontSize: 9, color: Color(0xFF7C8798))),
                              ]),
                            ));
                          })),
                      const SizedBox(height: 12),
                      Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                    color: const Color(0xFFEAF0FF),
                                    borderRadius: BorderRadius.circular(20)),
                                child: Text('$average/5   avg mood',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF1469FF)))),
                            Text('${recorded.length} check-ins this week',
                                style: const TextStyle(
                                    fontSize: 10, color: Color(0xFF7C8798))),
                          ]),
                    ])),
                const SizedBox(height: 12),
                _card(Row(children: [
                  Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: const Color(0xFF7954FF),
                          borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.favorite_border,
                          color: Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            todayMood == null
                                ? 'Today: No check-in yet'
                                : 'Today: ${todayMood.label} · ${todayMood.score}/5',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14223B))),
                        const SizedBox(height: 8),
                        Text(
                            todayMood == null
                                ? 'Go back to the daily check-in to save today’s mood.'
                                : 'Saving another check-in today replaces this one.',
                            style: const TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: Color(0xFF7C8798))),
                      ])),
                ])),
                const SizedBox(height: 12),
                Row(children: [
                  const Expanded(
                      child: Text('Recent journal entries',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF14223B)))),
                  TextButton(
                      onPressed: () => setState(() => _viewAll = !_viewAll),
                      child: Text(_viewAll ? 'Show less' : 'View all',
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF1469FF)))),
                ]),
                if (journals.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                          'No journal entries yet. Add your first entry below.',
                          style: const TextStyle(
                              color: Color(0xFF7C8798), fontSize: 12))),
                for (final journal in (_viewAll ? journals : journals.take(2)))
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                          color: const Color(0xFF7954FF),
                          borderRadius: BorderRadius.circular(24),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                              onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                          title: Text(journal.title),
                                          content: SingleChildScrollView(
                                              child: Text(journal.body.isEmpty
                                                  ? 'No reflection added.'
                                                  : journal.body)),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                child: const Text('Close'))
                                          ])),
                              child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(children: [
                                    Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(13)),
                                        child: const Icon(
                                            Icons.menu_book_outlined,
                                            color: Color(0xFF7954FF))),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(journal.title,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 8),
                                          Text(
                                              '${MaterialLocalizations.of(context).formatShortDate(journal.date)}${journal.mood < 0 ? "" : " · Mood ${journal.mood + 1}/5"}',
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11)),
                                        ])),
                                    const Icon(Icons.chevron_right,
                                        color: Colors.white),
                                  ]))))),
                FilledButton(
                    onPressed: () => _addJournal(moods),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1469FF),
                        minimumSize: const Size.fromHeight(54),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16)),
                    child: const Text('Add journal entry',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600))),
                const SizedBox(height: 10),
                Text(
                    widget.wellbeing != null && widget.uid != null
                        ? 'Your mood history and journals are saved privately to your student account.'
                        : 'Preview only · Entries clear when the app restarts.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFF7C8798))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
