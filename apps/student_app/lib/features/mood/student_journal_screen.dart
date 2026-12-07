import 'package:flutter/material.dart';
import 'journal_models.dart';

const _paper = [
  Color(0xFFEDE7F5),
  Color(0xFFDFF1EF),
  Color(0xFFF8F0D9),
  Color(0xFFF5E3E4)
];

/// Lets the active student read and edit their own private journal.
///
/// Firestore checks ownership on every read and write. Linked check-in moods
/// use picker indexes 0–4 for scores 1–5, with -1 for no linked check-in.
class StudentJournalScreen extends StatefulWidget {
  const StudentJournalScreen(
      {super.key,
      required this.journals,
      required this.entries,
      this.wellbeing,
      this.uid});
  final List<JournalEntry> journals;
  final List<MoodEntry> entries;
  final StudentWellbeing? wellbeing;
  final String? uid;

  @override
  State<StudentJournalScreen> createState() => _StudentJournalScreenState();
}

class _StudentJournalScreenState extends State<StudentJournalScreen> {
  String _search = '';
  bool _newestFirst = true;
  Stream<List<JournalEntry>>? _journals;
  Stream<List<MoodEntry>>? _moods;
  int _ownerVersion = 0;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  void _connect() {
    _ownerVersion++;
    final uid = widget.uid;
    _journals = uid == null ? null : widget.wellbeing?.watchJournals(uid);
    _moods = uid == null ? null : widget.wellbeing?.watchMoods(uid);
  }

  @override
  void didUpdateWidget(covariant StudentJournalScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.wellbeing != widget.wellbeing) {
      _search = '';
      _newestFirst = true;
      _connect();
      final journalRoute = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && journalRoute != null) {
          Navigator.of(context).popUntil((route) => route == journalRoute);
        }
      });
    }
  }

  Future<void> _edit(List<MoodEntry>? moods, [JournalEntry? existing]) async {
    if (existing == null && moods == null) return;
    final today = (moods ?? const <MoodEntry>[]).where(
        (entry) => DateUtils.isSameDay(entry.date, campusDay(DateTime.now())));
    final uid = widget.uid;
    final wellbeing = widget.wellbeing;
    final version = _ownerVersion;
    final result =
        await Navigator.of(context).push<JournalEntry>(MaterialPageRoute(
      builder: (context) => _JournalEditor(
        entry: existing,
        mood: today.isEmpty ? -1 : today.first.mood,
        id: existing?.id ?? (uid == null ? null : wellbeing?.newJournalId(uid)),
        save: uid == null || wellbeing == null
            ? null
            : (entry) async {
                if (!mounted ||
                    widget.uid != uid ||
                    widget.wellbeing != wellbeing ||
                    version != _ownerVersion) {
                  throw StateError('This student account has changed.');
                }
                await wellbeing.saveJournal(uid, entry);
              },
      ),
    ));
    if (!mounted || result == null || version != _ownerVersion) return;
    if (_journals == null) {
      setState(() {
        if (existing != null) {
          final index = widget.journals.indexOf(existing);
          if (index >= 0) widget.journals[index] = result;
        } else {
          widget.journals.insert(0, result);
        }
      });
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Journal entry saved.')));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JournalEntry>>(
      key: ValueKey('journals/${widget.uid}/$_ownerVersion'),
      stream: _journals,
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('My journal')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  snapshot.hasError
                      ? 'Could not load your journal. Check your connection, then go back and reopen it.'
                      : 'Loading your journal…',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        final journals = snapshot.data ?? widget.journals;
        if (widget.wellbeing == null) {
          return _buildJournal(context, journals, moods: widget.entries);
        }
        if (widget.uid == null) {
          return _buildJournal(context, journals,
              moods: null, moodStatus: 'Sign in to add a journal entry.');
        }
        return StreamBuilder<List<MoodEntry>>(
          key: ValueKey('moods/${widget.uid}/$_ownerVersion'),
          stream: _moods,
          builder: (context, moods) {
            if (moods.hasError) {
              return _buildJournal(context, journals,
                  moods: null,
                  moodStatus:
                      'Could not load today’s mood. Retry before adding a journal entry.',
                  retryMoods: () => setState(() =>
                      _moods = widget.wellbeing!.watchMoods(widget.uid!)));
            }
            if (moods.connectionState == ConnectionState.waiting ||
                !moods.hasData) {
              return _buildJournal(context, journals,
                  moods: null, moodStatus: 'Loading today’s mood...');
            }
            return _buildJournal(context, journals, moods: moods.data!);
          },
        );
      },
    );
  }

  Widget _buildJournal(BuildContext context, List<JournalEntry> journals,
      {required List<MoodEntry>? moods,
      String? moodStatus,
      VoidCallback? retryMoods}) {
    final notes = journals
        .where((note) =>
            '${note.title} ${note.body}'.toLowerCase().contains(_search))
        .toList()
      ..sort((a, b) =>
          _newestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date));
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(
          backgroundColor: const Color(0xFFF1F0EC),
          surfaceTintColor: Colors.transparent,
          foregroundColor: const Color(0xFF14223B),
          title: const Text('My journal',
              style: TextStyle(color: Color(0xFF14223B), fontSize: 17)),
          leading: IconButton(
              tooltip: 'Back from journal',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back))),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton(
          onPressed: moods == null ? null : () => _edit(moods),
          tooltip: 'Create journal entry',
          backgroundColor: const Color(0xFF1469FF),
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          child: const Icon(Icons.add, size: 30)),
      body: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                Color(0xFFE0F0F2),
                Color(0xFFF1F0EC),
                Color(0xFFF1F0EC)
              ],
                  stops: [
                0,
                0.5,
                1
              ])),
          child: Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
                children: [
                  const Text('my notes...',
                      style: TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF14223B),
                          letterSpacing: -1)),
                  const SizedBox(height: 10),
                  const Text('A little space for what’s on your mind.',
                      style: TextStyle(
                          fontSize: 13, height: 1.6, color: Color(0xFF7C8798))),
                  const SizedBox(height: 28),
                  if (moodStatus != null) ...[
                    Text(moodStatus),
                    if (retryMoods != null)
                      TextButton(
                          onPressed: retryMoods,
                          child: const Text('Retry today’s mood')),
                    const SizedBox(height: 16),
                  ],
                  Row(children: [
                    IconButton.filledTonal(
                        tooltip: _newestFirst
                            ? 'Newest first · Tap for oldest first'
                            : 'Oldest first · Tap for newest first',
                        onPressed: () =>
                            setState(() => _newestFirst = !_newestFirst),
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF7C8798)),
                        icon: const Icon(Icons.sort, size: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextField(
                            key: ValueKey(
                                'journal-search/${widget.uid}/$_ownerVersion'),
                            onChanged: (value) => setState(
                                () => _search = value.toLowerCase().trim()),
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF14223B)),
                            decoration: InputDecoration(
                                hintText: 'Search your notes',
                                hintStyle: const TextStyle(
                                    fontSize: 13, color: Color(0xFF7C8798)),
                                prefixIcon: const Icon(Icons.search,
                                    color: Color(0xFF7C8798)),
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(26),
                                    borderSide: BorderSide.none)))),
                  ]),
                  const SizedBox(height: 20),
                  if (notes.isEmpty)
                    Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(24)),
                        child: Column(children: [
                          const Icon(Icons.edit_note_rounded,
                              color: Color(0xFF1469FF), size: 44),
                          const SizedBox(height: 12),
                          Text(
                              journals.isEmpty
                                  ? 'No journal entries yet'
                                  : 'No matching notes',
                              style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF14223B))),
                          const SizedBox(height: 10),
                          Text(
                              journals.isEmpty
                                  ? 'Start with a title or a short note about something you want to remember.'
                                  : 'Try another word from the title or note, or clear the search.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Color(0xFF7C8798),
                                  fontSize: 13,
                                  height: 1.7)),
                          if (journals.isEmpty) ...[
                            const SizedBox(height: 18),
                            TextButton.icon(
                                onPressed:
                                    moods == null ? null : () => _edit(moods),
                                icon: const Icon(Icons.add),
                                label: const Text('Write your first entry')),
                          ],
                        ]))
                  else
                    LayoutBuilder(builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      final columns =
                          ((constraints.maxWidth + 12) / (140 * scale + 12))
                              .floor()
                              .clamp(1, 3);
                      final width =
                          (constraints.maxWidth - 12 * (columns - 1)) / columns;
                      return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: List.generate(notes.length, (index) {
                            final note = notes[index];
                            return SizedBox(
                                width: width,
                                child: Material(
                                    color: _paper[index % _paper.length],
                                    borderRadius: BorderRadius.circular(18),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => _edit(moods, note),
                                      child: Container(
                                          constraints: const BoxConstraints(
                                              minHeight: 190),
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(note.title,
                                                    maxLines: 3,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontSize: 15,
                                                        height: 1.4,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            Color(0xFF14223B))),
                                                const SizedBox(height: 10),
                                                Text(
                                                    MaterialLocalizations.of(
                                                            context)
                                                        .formatShortDate(
                                                            note.date),
                                                    style: const TextStyle(
                                                        color:
                                                            Color(0xFF7C8798),
                                                        fontSize: 10)),
                                                const SizedBox(height: 12),
                                                Text(
                                                    note.body.isEmpty
                                                        ? 'A moment to remember.'
                                                        : note.body,
                                                    maxLines: 7,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        height: 1.7,
                                                        color:
                                                            Color(0xFF536274))),
                                                const SizedBox(height: 16),
                                                const Icon(Icons.edit_outlined,
                                                    size: 17,
                                                    color: Color(0xFF7C8798)),
                                              ])),
                                    )));
                          }));
                    }),
                  const SizedBox(height: 22),
                  Text(
                      widget.wellbeing == null || widget.uid == null
                          ? 'Preview only · Notes clear when the app restarts.'
                          : 'Your journal is saved privately to your student account.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF7C8798))),
                ]),
          )),
        ),
      ),
    );
  }
}

class _JournalEditor extends StatefulWidget {
  const _JournalEditor({this.entry, required this.mood, this.id, this.save});
  final JournalEntry? entry;
  final int mood;
  final String? id;
  final Future<void> Function(JournalEntry)? save;

  @override
  State<_JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<_JournalEditor> {
  static const _maxTitleLength = 120;
  static const _maxBodyLength = 10000;
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.entry?.title);
  late final _body = TextEditingController(text: widget.entry?.body);
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final title = _title.text.trim();
    final entry = (
      id: widget.id,
      date: widget.entry?.date ?? DateTime.now(),
      title: title.isEmpty ? 'Untitled thought' : title,
      body: _body.text.trim(),
      mood: widget.entry?.mood ?? widget.mood,
    );
    setState(() => _saving = true);
    try {
      final save = widget.save;
      if (save != null) await save(entry);
      if (mounted) Navigator.pop<JournalEntry>(context, entry);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not save your journal entry. Your text is still here. Check your connection and tap Save again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(
          backgroundColor: const Color(0xFFF1F0EC),
          surfaceTintColor: Colors.transparent,
          foregroundColor: const Color(0xFF14223B),
          title: Text(widget.entry == null ? 'A new thought' : 'Your journal',
              style: const TextStyle(color: Color(0xFF14223B), fontSize: 17))),
      body: SafeArea(
          top: false,
          child: Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(padding: const EdgeInsets.all(24), children: [
              const Text('Take a breath. Make this space yours.',
                  style: TextStyle(
                      fontSize: 13, height: 1.7, color: Color(0xFF7C8798))),
              const SizedBox(height: 20),
              Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E7EF)),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x0614223B),
                            blurRadius: 16,
                            offset: Offset(0, 4)),
                      ]),
                  child: Form(
                      key: _formKey,
                      child: Column(children: [
                        TextFormField(
                            controller: _title,
                            cursorColor: const Color(0xFF1469FF),
                            maxLength: _maxTitleLength,
                            validator: (value) {
                              if ((value ?? '').trim().length >
                                  _maxTitleLength) {
                                return 'Keep your title to 120 characters or fewer.';
                              }
                              return null;
                            },
                            enabled: !_saving,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14223B)),
                            maxLines: null,
                            decoration: const InputDecoration(
                                labelText: 'Title (optional)',
                                errorMaxLines: 2,
                                hintStyle: TextStyle(color: Color(0xFF8995A7)),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none)),
                        const Divider(color: Color(0xFFE8ECF2)),
                        TextFormField(
                            controller: _body,
                            cursorColor: const Color(0xFF1469FF),
                            maxLength: _maxBodyLength,
                            validator: (value) {
                              final body = (value ?? '').trim();
                              if (body.length > _maxBodyLength) {
                                return 'Keep your note to 10,000 characters or fewer.';
                              }
                              if (body.isEmpty && _title.text.trim().isEmpty) {
                                return 'Enter a title or a note before saving.';
                              }
                              return null;
                            },
                            enabled: !_saving,
                            minLines: 10,
                            maxLines: null,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                                fontSize: 15,
                                height: 1.8,
                                color: Color(0xFF14223B)),
                            decoration: const InputDecoration(
                                labelText: 'Journal note',
                                hintText:
                                    'What’s on your mind?\n\nA thought, a feeling, a little moment…',
                                errorMaxLines: 2,
                                hintStyle: TextStyle(color: Color(0xFF8995A7)),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none)),
                      ]))),
              const SizedBox(height: 24),
              FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check, size: 20),
                  label: const Text('Save journal entry'),
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1469FF),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      minimumSize: const Size.fromHeight(54),
                      padding: const EdgeInsets.all(16))),
              const SizedBox(height: 14),
              Text(
                  widget.save == null
                      ? 'Notes clear when the app restarts.'
                      : 'Only your student account can access this journal.',
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFF7C8798))),
            ]),
          ))),
    );
  }
}
