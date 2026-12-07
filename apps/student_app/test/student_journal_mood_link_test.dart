import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/mood/student_journal_screen.dart';

MoodEntry _today(int mood) =>
    (date: campusDay(DateTime.now()), mood: mood, reflection: '');

void main() {
  late _Wellbeing wellbeing;
  setUp(() => wellbeing = _Wellbeing());
  tearDown(() => wellbeing.close());

  Widget journal(
          {String uid = 'student-a', List<MoodEntry> entries = const []}) =>
      MaterialApp(
          home: StudentJournalScreen(
              wellbeing: wellbeing,
              uid: uid,
              entries: entries,
              journals: const []));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.pumpAndSettle();
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 200,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  FloatingActionButton addButton(WidgetTester tester) =>
      tester.widget<FloatingActionButton>(find.byType(FloatingActionButton));

  Future<void> writeEntry(WidgetTester tester, String title) async {
    await tap(tester, find.byTooltip('Create journal entry'));
    await tester.enterText(find.byType(TextFormField).first, title);
    await tap(tester, find.text('Save journal entry'));
  }

  testWidgets(
      'Home Journal links the real saved mood after its owner stream loads',
      (tester) async {
    const profile = UserProfile(
        uid: 'student-a',
        displayName: 'Synthetic Student',
        role: 'student',
        status: 'active',
        anonymousChat: true,
        notificationsEnabled: false);
    await tester.pumpWidget(MaterialApp(
        home: StudentDashboardScreen(profile: profile, wellbeing: wellbeing)));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal'));
    expect(addButton(tester).onPressed, isNull);
    expect(find.text('Loading today’s mood...'), findsOneWidget);
    expect(wellbeing.watchedOwners, ['student-a']);
    wellbeing.moods('student-a').add([_today(4)]);
    await tester.pumpAndSettle();
    expect(addButton(tester).onPressed, isNotNull);
    await writeEntry(tester, 'Home route entry');
    expect(wellbeing.attempts.single.uid, 'student-a');
    expect(wellbeing.attempts.single.entry.mood, 4);
  });

  testWidgets('an empty real stream uses no mood instead of a stale input list',
      (tester) async {
    await tester.pumpWidget(journal(entries: [_today(4)]));
    await tester.pumpAndSettle();
    expect(addButton(tester).onPressed, isNull);
    wellbeing.moods('student-a').add([]);
    await tester.pumpAndSettle();
    await writeEntry(tester, 'No check-in today');
    expect(wellbeing.attempts.single.entry.mood, -1);
  });

  testWidgets('mood errors keep creation blocked until a successful retry',
      (tester) async {
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    wellbeing
        .moods('student-a')
        .addError(StateError('Private backend details'));
    await tester.pumpAndSettle();
    expect(addButton(tester).onPressed, isNull);
    expect(find.textContaining('Could not load today’s mood.'), findsOneWidget);
    expect(find.textContaining('Private backend details'), findsNothing);
    await tap(tester, find.text('Retry today’s mood'));
    expect(wellbeing.watchedOwners, ['student-a', 'student-a']);
    expect(addButton(tester).onPressed, isNull);
    wellbeing.moods('student-a').add([_today(1)]);
    await tester.pumpAndSettle();
    await writeEntry(tester, 'Recovered entry');
    expect(wellbeing.attempts.single.entry.mood, 1);
  });

  testWidgets('owner changes discard the old stream and ignore its late values',
      (tester) async {
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    wellbeing.moods('student-a').add([_today(4)]);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Old private search');
    await tester.pumpWidget(journal(uid: 'student-b'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '');
    expect(wellbeing.moods('student-a').hasListener, isFalse);
    wellbeing.moods('student-a').add([_today(3)]);
    await tester.pumpAndSettle();
    expect(addButton(tester).onPressed, isNull);
    wellbeing.moods('student-b').add([_today(0)]);
    await tester.pumpAndSettle();
    await writeEntry(tester, 'New owner entry');
    expect(wellbeing.attempts.single.uid, 'student-b');
    expect(wellbeing.attempts.single.entry.mood, 0);
  });

  testWidgets(
      'existing entries keep their linked mood even if today fails to load',
      (tester) async {
    wellbeing.entries = [
      (
        id: 'saved-entry',
        date: DateTime.now(),
        title: 'Saved title',
        body: 'Saved body',
        mood: 2
      ),
    ];
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    wellbeing.moods('student-a').addError(StateError('Unavailable'));
    await tester.pumpAndSettle();
    expect(addButton(tester).onPressed, isNull);
    await tap(tester, find.text('Saved title'));
    await tester.enterText(find.byType(TextFormField).first, 'Edited title');
    await tap(tester, find.text('Save journal entry'));
    expect(wellbeing.attempts.single.entry.id, 'saved-entry');
    expect(wellbeing.attempts.single.entry.mood, 2);
  });

  testWidgets('a late old save cannot close a returned account’s new editor',
      (tester) async {
    wellbeing.saveWait = Completer<void>();
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    wellbeing.moods('student-a').add([_today(4)]);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Create journal entry'));
    await tester.enterText(
        find.byType(TextFormField).first, 'Old pending entry');
    await tap(tester, find.text('Save journal entry'));
    expect(wellbeing.attempts, hasLength(1));
    await tester.pumpWidget(journal(uid: 'student-b'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    wellbeing.moods('student-a').add([]);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Create journal entry'));
    await tester.enterText(find.byType(TextFormField).first, 'New draft');
    wellbeing.saveWait!.complete();
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'New draft');
    expect(find.text('Journal entry saved.'), findsNothing);
  });

  testWidgets('disposing the journal cancels its owner mood listener',
      (tester) async {
    await tester.pumpWidget(journal());
    await tester.pumpAndSettle();
    expect(wellbeing.moods('student-a').hasListener, isTrue);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    expect(wellbeing.moods('student-a').hasListener, isFalse);
    wellbeing.moods('student-a').add([_today(4)]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _Wellbeing extends Fake implements StudentWellbeing {
  final controllers = <String, StreamController<List<MoodEntry>>>{};
  final watchedOwners = <String>[];
  final attempts = <({String uid, JournalEntry entry})>[];
  List<JournalEntry> entries = [];
  Completer<void>? saveWait;

  StreamController<List<MoodEntry>> moods(String uid) => controllers
      .putIfAbsent(uid, () => StreamController<List<MoodEntry>>.broadcast());

  @override
  Stream<List<MoodEntry>> watchMoods(String uid) {
    watchedOwners.add(uid);
    return moods(uid).stream.map((entries) => entries);
  }

  @override
  Stream<List<JournalEntry>> watchJournals(String uid) => Stream.value(entries);

  @override
  Stream<
      List<
          ({
            String title,
            String description,
            String category,
            String link
          })>> watchPublishedResources() => Stream.value([]);

  @override
  String newJournalId(String uid) => '$uid-entry';

  @override
  Future<void> saveJournal(String uid, JournalEntry entry) async {
    attempts.add((uid: uid, entry: entry));
    await saveWait?.future;
  }

  Future<void> close() async {
    for (final controller in controllers.values) {
      await controller.close();
    }
  }
}
