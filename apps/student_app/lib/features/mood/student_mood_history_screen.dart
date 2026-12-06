import 'package:flutter/material.dart';

typedef MoodEntry = ({DateTime date, int mood, String reflection});
typedef JournalEntry = ({DateTime date, String title, String body, int mood});

class StudentMoodHistoryScreen extends StatefulWidget {
  const StudentMoodHistoryScreen({
    super.key,
    required this.entries,
    required this.journals,
    required this.onBack,
  });

  final List<MoodEntry> entries;
  final List<JournalEntry> journals;
  final VoidCallback onBack;

  @override
  State<StudentMoodHistoryScreen> createState() =>
      _StudentMoodHistoryScreenState();
}

class _StudentMoodHistoryScreenState extends State<StudentMoodHistoryScreen> {
  static const _blue = Color(0xFF1469FF);
  static const _purple = Color(0xFF7954FF);
  static const _ink = Color(0xFF14223B);
  static const _muted = Color(0xFF7C8798);
  static const _labels = ['Very low', 'Low', 'Okay', 'Good', 'Great'];
  bool _viewAll = false;

  List<JournalEntry> get _journalEntries => [
        ...widget.journals,
        for (final entry in widget.entries)
          if (entry.reflection.isNotEmpty)
            (
              date: entry.date,
              title: 'Daily reflection',
              body: entry.reflection,
              mood: entry.mood
            ),
      ]..sort((a, b) => b.date.compareTo(a.date));

  Future<void> _addJournal() async {
    final title = TextEditingController();
    final body = TextEditingController();
    final entry = await showModalBottomSheet<JournalEntry>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              24, 8, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Add journal entry',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 20),
              TextField(
                  controller: title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 16),
              TextField(
                  controller: body,
                  minLines: 4,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'Your thoughts', alignLabelWithHint: true)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  final today = widget.entries.where((entry) =>
                      DateUtils.isSameDay(entry.date, DateTime.now()));
                  Navigator.pop(context, (
                    date: DateTime.now(),
                    title: title.text.trim().isEmpty
                        ? 'Journal entry'
                        : title.text.trim(),
                    body: body.text.trim(),
                    mood: today.isEmpty ? -1 : today.first.mood,
                  ));
                },
                style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    minimumSize: const Size.fromHeight(50)),
                child: const Text('Save entry'),
              ),
            ],
          ),
        ),
      ),
    );
    // Wait for the sheet's closing transition before disposing its controllers.
    if (mounted && entry != null) {
      setState(() => widget.journals.insert(0, entry));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    title.dispose();
    body.dispose();
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday =
        DateUtils.dateOnly(now).subtract(Duration(days: now.weekday - 1));
    final demo = widget.entries.isEmpty;
    final values = List<int?>.generate(7, (index) {
      if (demo) return [3, 4, 2, 3, 5, 4, 4][index];
      final matches = widget.entries.where((entry) =>
          DateUtils.isSameDay(entry.date, monday.add(Duration(days: index))));
      return matches.isEmpty ? null : matches.first.mood + 1;
    });
    final recorded = values.whereType<int>().toList();
    final average = recorded.isEmpty
        ? '—'
        : (recorded.reduce((a, b) => a + b) / recorded.length)
            .toStringAsFixed(1);
    final today =
        widget.entries.where((entry) => DateUtils.isSameDay(entry.date, now));
    final journals = _journalEntries;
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
                            foregroundColor: _ink, padding: EdgeInsets.zero))),
                const Text('Mood history',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: _ink)),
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
                                    color: _ink)),
                            Text('1 · Very low      5 · Great',
                                style: TextStyle(fontSize: 10, color: _muted)),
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
                                                  fontSize: 10, color: _ink)),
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
                                                              ? _blue
                                                              : _purple,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              7)))),
                                        ])),
                                const SizedBox(height: 8),
                                Text(days[index],
                                    style: const TextStyle(
                                        fontSize: 9, color: _muted)),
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
                                        fontSize: 11, color: _blue))),
                            Text(
                                '${recorded.length} check-ins${demo ? " · Sample week" : " this week"}',
                                style: const TextStyle(
                                    fontSize: 10, color: _muted)),
                          ]),
                    ])),
                const SizedBox(height: 12),
                _card(Row(children: [
                  Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: _purple,
                          borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.favorite_border,
                          color: Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            today.isEmpty
                                ? 'Today: No check-in yet'
                                : 'Today: ${_labels[today.first.mood]} · ${today.first.mood + 1}/5',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _ink)),
                        const SizedBox(height: 8),
                        const Text(
                            'Your feelings can change. Every check-in counts.',
                            style: TextStyle(
                                fontSize: 12, height: 1.5, color: _muted)),
                      ])),
                ])),
                const SizedBox(height: 12),
                Row(children: [
                  const Expanded(
                      child: Text('Recent journal entries',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _ink))),
                  TextButton(
                      onPressed: () => setState(() => _viewAll = !_viewAll),
                      child: Text(_viewAll ? 'Show less' : 'View all',
                          style: const TextStyle(fontSize: 11, color: _blue))),
                ]),
                if (journals.isEmpty)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                          'No journal entries yet. Add your first entry below.',
                          style: const TextStyle(color: _muted, fontSize: 12))),
                for (final journal in (_viewAll ? journals : journals.take(2)))
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                          color: _purple,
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
                                            color: _purple)),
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
                    onPressed: _addJournal,
                    style: FilledButton.styleFrom(
                        backgroundColor: _blue,
                        minimumSize: const Size.fromHeight(54),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16)),
                    child: const Text('Add journal entry',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600))),
                const SizedBox(height: 10),
                const Text('Entries are kept for this session only.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: _muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
