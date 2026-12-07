import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/mood/student_journal_screen.dart';
import 'package:mindcare_student/features/resources/student_resources_screen.dart';

typedef _Resource = ({
  String title,
  String description,
  String category,
  String link,
});

const _student = UserProfile(
    uid: 'student-a',
    displayName: 'Synthetic Student',
    role: 'student',
    status: 'active',
    anonymousChat: true,
    notificationsEnabled: false);

_Resource _resource(String title) => (
      title: title,
      description: 'Published wellbeing information',
      category: 'Campus wellbeing',
      link: '',
    );

void main() {
  late _Wellbeing wellbeing;
  setUp(() => wellbeing = _Wellbeing());
  tearDown(() => wellbeing.updates.close());

  Widget dashboard({StudentWellbeing? service}) => MaterialApp(
      home: StudentDashboardScreen(
          wellbeing: service ?? wellbeing, profile: _student));

  Future<void> showSuggestions(WidgetTester tester) async {
    if (find.text('View all').evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.text('View all'), 250,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.text('View all'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Home selects two published titles alphabetically and updates live',
      (tester) async {
    wellbeing.resources = [
      _resource('Zebra topic'),
      _resource('Apple topic'),
      _resource('Birch topic')
    ];
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    await showSuggestions(tester);
    expect(find.text('Suggested resources'), findsOneWidget);
    expect(find.text('Apple topic'), findsOneWidget);
    expect(find.text('Birch topic'), findsOneWidget);
    expect(find.text('Zebra topic'), findsNothing);
    expect(tester.getTopLeft(find.text('Apple topic')).dx,
        lessThan(tester.getTopLeft(find.text('Birch topic')).dx));
    wellbeing.updates.add([]);
    await tester.pumpAndSettle();
    expect(find.text('Apple topic'), findsNothing);
    expect(find.textContaining('No published resources yet.'), findsOneWidget);
  });

  testWidgets('View all opens Resources and a suggestion focuses its title',
      (tester) async {
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    await showSuggestions(tester);
    await tap(tester, find.text('View all'));
    expect(
        tester
            .widget<StudentResourcesScreen>(find.byType(StudentResourcesScreen))
            .initialQuery,
        '');
    await tap(tester, find.byTooltip('Back to dashboard'));
    await tap(tester, find.text('A published topic'));
    expect(
        tester
            .widget<StudentResourcesScreen>(find.byType(StudentResourcesScreen))
            .initialQuery,
        'A published topic');
    expect(tester.takeException(), isNull);
  });

  testWidgets('suggestions show loading, safe error and successful retry',
      (tester) async {
    wellbeing.wait = Completer<void>();
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    await showSuggestions(tester);
    expect(find.text('Loading suggested resources...'), findsOneWidget);
    wellbeing.fail = true;
    wellbeing.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Could not load suggested resources.'), findsOneWidget);
    expect(find.textContaining('Private backend details'), findsNothing);
    wellbeing.fail = false;
    await tap(tester, find.text('Retry resources'));
    expect(find.text('A published topic'), findsOneWidget);
  });

  testWidgets('changing the wellbeing service clears previous suggestions',
      (tester) async {
    await tester.pumpWidget(dashboard());
    await tester.pumpAndSettle();
    await showSuggestions(tester);
    expect(find.text('A published topic'), findsOneWidget);
    final replacement = _Wellbeing()..wait = Completer<void>();
    addTearDown(replacement.updates.close);
    await tester.pumpWidget(dashboard(service: replacement));
    await tester.pumpAndSettle();
    expect(find.text('A published topic'), findsNothing);
    expect(find.text('Loading suggested resources...'), findsOneWidget);
    replacement.resources = [];
    replacement.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('No published resources yet.'), findsOneWidget);
  });

  testWidgets('suggestion cards fit small screens with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    wellbeing.resources = [
      _resource('A longer published resource title for students'),
      _resource('Another campus support resource')
    ];
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
        home: StudentDashboardScreen(wellbeing: wellbeing, profile: _student)));
    await tester.pumpAndSettle();
    await showSuggestions(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('journal distinguishes saved account data from isolated previews',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: StudentJournalScreen(
            journals: const [],
            entries: const [],
            wellbeing: wellbeing,
            uid: _student.uid)));
    await tester.pumpAndSettle();
    final saved =
        find.text('Your journal is saved privately to your student account.');
    await tester.scrollUntilVisible(saved, 200,
        scrollable: find.byType(Scrollable).first);
    expect(saved, findsOneWidget);
    await tester.pumpWidget(const MaterialApp(
        home: StudentJournalScreen(journals: [], entries: [])));
    await tester.pumpAndSettle();
    final preview =
        find.text('Preview only · Notes clear when the app restarts.');
    await tester.scrollUntilVisible(preview, 200,
        scrollable: find.byType(Scrollable).first);
    expect(preview, findsOneWidget);
  });
}

class _Wellbeing extends Fake implements StudentWellbeing {
  final updates = StreamController<List<_Resource>>.broadcast();
  List<_Resource> resources = [_resource('A published topic')];
  Completer<void>? wait;
  bool fail = false;

  @override
  Stream<List<_Resource>> watchPublishedResources() {
    return Stream.multi((controller) {
      var cancelled = false;
      final subscription = updates.stream.listen(controller.add);
      controller.onCancel = () {
        cancelled = true;
        unawaited(subscription.cancel());
      };
      Future<void> load() async {
        await wait?.future;
        if (cancelled) return;
        if (fail) {
          controller.addError(StateError('Private backend details'));
          controller.close();
        } else {
          controller.add(resources);
        }
      }

      unawaited(load());
    });
  }

  @override
  Stream<List<JournalEntry>> watchJournals(String uid) => Stream.value([]);

  @override
  Stream<List<MoodEntry>> watchMoods(String uid) => Stream.value([]);
}
