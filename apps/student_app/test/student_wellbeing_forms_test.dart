import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/mood/student_journal_screen.dart';
import 'package:mindcare_student/features/mood/student_mood_screen.dart';

void main() {
  late _Wellbeing wellbeing;
  setUp(() => wellbeing = _Wellbeing());
  tearDown(() => wellbeing.journalUpdates.close());

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.pumpAndSettle();
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 200,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openJournalEditor(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        home: StudentJournalScreen(
            journals: const [],
            entries: const [],
            wellbeing: wellbeing,
            uid: 'student-a')));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Create journal entry'));
    expect(find.byType(TextFormField), findsNWidgets(2));
  }

  Future<void> openMood(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentMoodScreen(wellbeing: wellbeing, uid: 'student-a'))));
    await tester.pumpAndSettle();
  }

  testWidgets('blank journal entries stay in the editor without a save',
      (tester) async {
    await openJournalEditor(tester);
    await tester.enterText(find.byType(TextFormField).at(0), '   ');
    await tester.enterText(find.byType(TextFormField).at(1), '   ');
    await tap(tester, find.text('Save journal entry'));
    expect(find.text('Enter a title or a note before saving.'), findsOneWidget);
    expect(find.text('A new thought'), findsOneWidget);
    expect(wellbeing.journalAttempts, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a title-only journal is saved under its student owner',
      (tester) async {
    await openJournalEditor(tester);
    await tester.enterText(find.byType(TextFormField).at(0), '  A small win  ');
    await tap(tester, find.text('Save journal entry'));
    expect(wellbeing.savedOwner, 'student-a');
    final entry = wellbeing.journalAttempts.single;
    expect(entry.title, 'A small win');
    expect(entry.body, '');
    expect(entry.mood, -1);
    expect(entry.id, 'entry-1');
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('A small win'), findsOneWidget);
  });

  testWidgets('a note without a title uses the untitled fallback',
      (tester) async {
    await openJournalEditor(tester);
    await tester.enterText(
        find.byType(TextFormField).at(1), '  Something to remember.  ');
    await tap(tester, find.text('Save journal entry'));
    final entry = wellbeing.journalAttempts.single;
    expect(entry.title, 'Untitled thought');
    expect(entry.body, 'Something to remember.');
    expect(find.text('Untitled thought'), findsOneWidget);
  });

  testWidgets('failed journal saves retain the draft and reuse its entry ID',
      (tester) async {
    wellbeing.failJournal = true;
    await openJournalEditor(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'Keep this title');
    await tester.enterText(find.byType(TextFormField).at(1), 'Keep this note');
    await tap(tester, find.text('Save journal entry'));
    expect(find.textContaining('Your text is still here.'), findsOneWidget);
    expect(find.textContaining('Private backend details'), findsNothing);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(0))
            .controller!
            .text,
        'Keep this title');
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).at(1))
            .controller!
            .text,
        'Keep this note');
    expect(wellbeing.journalAttempts.single.id, 'entry-1');

    wellbeing.failJournal = false;
    await tap(tester, find.text('Save journal entry'));
    expect(wellbeing.journalAttempts.map((entry) => entry.id),
        ['entry-1', 'entry-1']);
    expect(wellbeing.createdJournalIds, 1);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Keep this title'), findsOneWidget);
  });

  testWidgets('reflection limit uses UTF-16 and permits its exact boundary',
      (tester) async {
    await openMood(tester);
    await tap(tester, find.text('Great'));
    final tooLong = '🙂' * 1001;
    expect(tooLong.length, 2002);
    await tester.enterText(find.byType(TextField), tooLong);
    await tap(tester, find.text("Save today's mood"));
    expect(find.text('Keep your reflection to 2,000 characters or fewer.'),
        findsOneWidget);
    expect(wellbeing.moodSaves, 0);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        tooLong);

    final allowed = '🙂' * 1000;
    await tester.enterText(find.byType(TextField), allowed);
    await tap(tester, find.text("Save today's mood"));
    expect(wellbeing.moodSaves, 1);
    expect(wellbeing.savedMood, 4);
    expect(wellbeing.savedReflection, allowed);
    expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
    expect(find.text("Today's mood recorded."), findsOneWidget);
  });

  testWidgets('a very-low check-in allows an empty optional reflection',
      (tester) async {
    await openMood(tester);
    await tap(tester, find.text('Very low'));
    await tester.enterText(find.byType(TextField), '   ');
    await tap(tester, find.text("Save today's mood"));
    expect(wellbeing.moodSaves, 1);
    expect(wellbeing.savedMood, 0);
    expect(wellbeing.savedReflection, '');
    expect(find.text("Today's mood recorded."), findsOneWidget);
  });
}

class _Wellbeing extends Fake implements StudentWellbeing {
  final journalUpdates = StreamController<List<JournalEntry>>.broadcast();
  final journalAttempts = <JournalEntry>[];
  final journals = <JournalEntry>[];
  bool failJournal = false;
  int createdJournalIds = 0;
  String? savedOwner;
  int moodSaves = 0;
  int? savedMood;
  String? savedReflection;

  @override
  Stream<List<MoodEntry>> watchMoods(String uid) => Stream.value([]);

  @override
  Stream<List<JournalEntry>> watchJournals(String uid) async* {
    yield journals;
    yield* journalUpdates.stream;
  }

  @override
  String newJournalId(String uid) => 'entry-${++createdJournalIds}';

  @override
  Future<void> saveJournal(String uid, JournalEntry entry) async {
    savedOwner = uid;
    journalAttempts.add(entry);
    if (failJournal) throw StateError('Private backend details');
    journals.add(entry);
    journalUpdates.add(List.of(journals));
  }

  @override
  Future<void> saveMood(int mood, String reflection) async {
    moodSaves++;
    savedMood = mood;
    savedReflection = reflection;
  }
}
