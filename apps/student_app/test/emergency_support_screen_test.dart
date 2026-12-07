import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/features/resources/student_resources_screen.dart';
import 'package:mindcare_student/features/support/student_emergency_support_screen.dart';
import 'package:mindcare_student/features/support/student_support_contacts.dart';

void main() {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final launchedUrls = <String>[];
  var launchSucceeded = true;
  var launchThrows = false;
  String? copiedDetails;

  setUp(() {
    launchedUrls.clear();
    launchSucceeded = true;
    launchThrows = false;
    copiedDetails = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async {
      expect(call.method, 'launch');
      launchedUrls.add((call.arguments as Map)['url'] as String);
      if (launchThrows) throw PlatformException(code: 'synthetic_failure');
      return launchSucceeded;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedDetails = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget support() => MaterialApp(
        home: Scaffold(
          body: StudentEmergencySupportScreen(
              onBack: () {}, onOpenBreathing: () {}),
        ),
      );

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final textScale in [1.0, 2.0]) {
    testWidgets('Contact popup fits a small phone at text scale $textScale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: StudentEmergencySupportScreen(
            onBack: () {},
            onOpenBreathing: () {},
          ),
        ),
      ));

      final contactButton = find.text('Contact support');
      await tester.ensureVisible(contactButton);
      await tester.pumpAndSettle();
      await tester.tap(contactButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final closeButton = find.text('Close');
      await tester.ensureVisible(closeButton);
      await tester.pumpAndSettle();
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Contact button shows call choices and Close dismisses them',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StudentEmergencySupportScreen(
          onBack: () {},
          onOpenBreathing: () {},
        ),
      ),
    ));

    await tester.tap(find.text('Contact support'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(nationalHelplineName), findsOneWidget);
    expect(find.text('Call 1926'), findsOneWidget);
    expect(find.text('Text 1926'), findsOneWidget);
    expect(find.text(campusCounsellingName), findsOneWidget);
    expect(find.textContaining(campusCounsellingHours), findsOneWidget);
    expect(find.textContaining('not a 24/7 emergency service'), findsOneWidget);
    expect(
        find.text('Last checked: $supportContactsLastChecked'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('You are not alone'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(launchedUrls, isEmpty);
  });

  for (final contact in [
    ('Call 1926', nationalHelplineCallUrl),
    ('Text 1926', nationalHelplineSmsUrl),
    ('Helpline official source', nationalHelplineWebsite),
    ('Call OUSL', campusCounsellingCallUrl),
    ('Call OUSL mobile', campusCounsellingMobileUrl),
    ('OUSL WhatsApp', campusCounsellingWhatsAppUrl),
    ('Email OUSL', campusCounsellingEmailUrl),
    ('OUSL official source', campusCounsellingWebsite),
  ]) {
    testWidgets(
        '${contact.$1} opens its verified link through the mocked launcher',
        (tester) async {
      await tester.pumpWidget(support());
      await tap(tester, 'Contact support');
      await tap(tester, contact.$1);
      expect(launchedUrls, [contact.$2]);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Copy details'), findsNothing);
    });
  }

  testWidgets('unavailable dialler can copy the selected helpline number',
      (tester) async {
    launchSucceeded = false;
    await tester.pumpWidget(support());
    await tap(tester, 'Contact support');
    await tap(tester, 'Call 1926');
    expect(find.textContaining('Could not open the app.'), findsOneWidget);
    await tap(tester, 'Copy details');
    expect(copiedDetails, nationalHelplineNumber);
    expect(launchedUrls, [nationalHelplineCallUrl]);
  });

  testWidgets('launcher error can copy the selected campus email',
      (tester) async {
    launchThrows = true;
    await tester.pumpWidget(support());
    await tap(tester, 'Contact support');
    await tap(tester, 'Email OUSL');
    await tap(tester, 'Copy details');
    expect(copiedDetails, campusCounsellingEmail);
    expect(launchedUrls, [campusCounsellingEmailUrl]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Resources uses the same named campus contact and checked source',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: StudentResourcesScreen()));
    await tester.scrollUntilVisible(find.text('WhatsApp'), 250,
        scrollable: find.byType(Scrollable).first);
    await tap(tester, 'WhatsApp');
    expect(launchedUrls, [campusCounsellingWhatsAppUrl]);
    await tester.scrollUntilVisible(find.textContaining('Last checked:'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Last checked: $supportContactsLastChecked'),
        findsOneWidget);
    await tap(tester, 'Visit OUSL counselling page');
    expect(launchedUrls.last, campusCounsellingWebsite);
  });
}
