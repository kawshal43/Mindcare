import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/dashboard/student_dashboard_screen.dart';
import 'package:mindcare_student/features/resources/student_resources_screen.dart';
import 'package:mindcare_student/features/search/student_search_screen.dart';
import 'package:mindcare_student/features/support/student_support_screen.dart';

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
const _resource = (
  title: 'Study breaks',
  description: 'Ideas for resting between assignments',
  category: 'Academic wellbeing',
  link: 'https://example.test/study',
);

void main() {
  late _Wellbeing wellbeing;
  late _Messaging messaging;

  setUp(() {
    wellbeing = _Wellbeing();
    messaging = _Messaging();
  });
  tearDown(() async {
    await wellbeing.updates.close();
  });

  Widget search({UserProfile? profile = _student, Key? key}) => MaterialApp(
        home: StudentSearchScreen(
            key: key,
            wellbeing: wellbeing,
            messaging: messaging,
            profile: profile,
            focusSearch: false),
      );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('Home search and filter controls open the real search screen',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: StudentDashboardScreen(
            profile: _student, messaging: messaging, wellbeing: wellbeing)));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('home-search')));
    expect(find.byType(StudentSearchScreen), findsOneWidget);
    expect(find.text('Study breaks'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tap(tester, find.byTooltip('Search filters'));
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    expect(
        tester
            .widget<StudentSearchScreen>(find.byType(StudentSearchScreen))
            .focusSearch,
        isFalse);
  });

  testWidgets('query searches resource title, description, category and names',
      (tester) async {
    await tester.pumpWidget(search());
    await tester.pumpAndSettle();
    for (final query in ['study', ' RESTING ', 'academic']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.text('Study breaks'), findsOneWidget);
      expect(find.text('Dr Synthetic'), findsNothing);
    }
    await tester.enterText(find.byType(TextField), 'synthetic');
    await tester.pumpAndSettle();
    expect(find.text('Dr Synthetic'), findsOneWidget);
    expect(find.text('Study breaks'), findsNothing);
    await tester.enterText(find.byType(TextField), 'no matching phrase');
    await tester.pumpAndSettle();
    expect(find.textContaining('No resources match'), findsOneWidget);
    expect(find.textContaining('No counsellors match'), findsOneWidget);
  });

  testWidgets('filters select resource or counsellor results without reloading',
      (tester) async {
    await tester.pumpWidget(search());
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(ChoiceChip, 'Resources'));
    expect(find.text('Study breaks'), findsOneWidget);
    expect(find.text('Dr Synthetic'), findsNothing);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Counsellors'));
    expect(find.text('Study breaks'), findsNothing);
    expect(find.text('Dr Synthetic'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'All'));
    expect(find.text('Study breaks'), findsOneWidget);
    expect(wellbeing.watchCalls, 1);
    expect(messaging.watchCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('result navigation reuses resource and counsellor searches',
      (tester) async {
    await tester.pumpWidget(search());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Study breaks'));
    expect(find.byType(StudentResourcesScreen), findsOneWidget);
    expect(
        tester
            .widget<StudentResourcesScreen>(find.byType(StudentResourcesScreen))
            .initialQuery,
        'Study breaks');
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Study breaks'), findsWidgets);
    await tap(tester, find.byTooltip('Back to dashboard'));
    await tap(tester, find.text('Dr Synthetic'));
    expect(find.byType(StudentSupportScreen), findsOneWidget);
    expect(
        tester
            .widget<StudentSupportScreen>(find.byType(StudentSupportScreen))
            .initialQuery,
        'Dr Synthetic');
    expect(find.text('Other Counsellor'), findsNothing);
  });

  testWidgets('loading, independent errors, retries and empty states are real',
      (tester) async {
    wellbeing.wait = Completer<void>();
    messaging.fail = true;
    await tester.pumpWidget(search());
    await tester.pumpAndSettle();
    expect(find.text('Loading published resources...'), findsOneWidget);
    expect(find.text('Could not load counsellors.'), findsOneWidget);
    messaging.fail = false;
    messaging.counsellors = [];
    await tap(tester, find.text('Retry'));
    expect(find.text('No counsellors are listed right now.'), findsOneWidget);
    wellbeing.fail = true;
    wellbeing.wait!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Could not load published resources.'), findsOneWidget);
    wellbeing.fail = false;
    wellbeing.resources = [];
    await tap(tester, find.text('Retry'));
    expect(find.text('No published resources yet.'), findsOneWidget);
  });

  testWidgets('account change clears query, filter and old subscriptions',
      (tester) async {
    await tester.pumpWidget(search());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'old query');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Resources'));
    const next = UserProfile(
        uid: 'student-b',
        displayName: 'Another Synthetic Student',
        role: 'student',
        status: 'active',
        anonymousChat: true,
        notificationsEnabled: false);
    await tester.pumpWidget(search(profile: next));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
            .selected,
        isTrue);
    expect(wellbeing.cancelCalls, 1);
    expect(wellbeing.watchCalls, 2);
    await tester.pumpWidget(search(profile: null));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Sign in with an active student'), findsOneWidget);
    expect(find.text('Study breaks'), findsNothing);
    expect(find.text('Dr Synthetic'), findsNothing);
    expect(wellbeing.watchCalls, 2);
  });

  testWidgets('resource screen search and error retry preserve the query',
      (tester) async {
    wellbeing.fail = true;
    await tester.pumpWidget(MaterialApp(
        home: StudentResourcesScreen(
            wellbeing: wellbeing, initialQuery: 'academic')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Retry'), 200,
        scrollable: find.byType(Scrollable).first);
    wellbeing.fail = false;
    await tap(tester, find.text('Retry'));
    expect(find.text('Study breaks'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'academic');
    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.pumpAndSettle();
    expect(find.textContaining('No resources match'), findsOneWidget);
  });

  testWidgets('search fits a small phone with keyboard and large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
        home: StudentSearchScreen(
            wellbeing: wellbeing,
            messaging: messaging,
            profile: _student,
            focusSearch: false)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1800));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _Wellbeing extends Fake implements StudentWellbeing {
  final updates = StreamController<List<_Resource>>.broadcast();
  List<_Resource> resources = [_resource];
  Completer<void>? wait;
  bool fail = false;
  int watchCalls = 0;
  int cancelCalls = 0;

  @override
  Stream<List<_Resource>> watchPublishedResources() {
    return Stream.multi((controller) {
      watchCalls++;
      var cancelled = false;
      final subscription = updates.stream.listen(controller.add);
      controller.onCancel = () {
        cancelled = true;
        cancelCalls++;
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
}

class _Messaging extends Fake implements MindCareMessaging {
  bool fail = false;
  int watchCalls = 0;
  List<CounsellorProfile> counsellors = [
    const CounsellorProfile(
        uid: 'counsellor-a', displayName: 'Dr Synthetic', isOnDuty: true),
    const CounsellorProfile(
        uid: 'counsellor-b', displayName: 'Other Counsellor', isOnDuty: false),
  ];

  @override
  Stream<List<CounsellorProfile>> watchCounsellors() async* {
    watchCalls++;
    if (fail) throw StateError('Private backend details');
    yield counsellors;
  }

  @override
  Stream<List<Conversation>> watchConversations(String uid,
          {required String role}) =>
      Stream.value([]);

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) =>
      Stream.value([]);
}
