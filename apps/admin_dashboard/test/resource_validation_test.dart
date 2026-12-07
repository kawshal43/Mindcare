import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_theme.dart';
import 'package:mindcare_admin/features/resources/support_resources_screen.dart';
import 'package:mindcare_admin/shared/admin_models.dart';

void main() {
  Future<void> pumpResources(
      WidgetTester tester, List<SupportResource> submissions) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AdminTheme.buildTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SupportResourcesScreen(
            resources: const [],
            onAddResource: (
                {required title,
                required category,
                required description,
                required published,
                required link}) async {
              submissions.add(SupportResource(
                id: '',
                title: title,
                category: category,
                description: description,
                published: published,
                link: link,
                updatedDateLabel: '',
              ));
              return true;
            },
            onUpdateResource: (_) async =>
                fail('An add form must not update a resource.'),
            onDeleteResource: (_) async =>
                fail('An add form must not delete a resource.'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder field(int index) => find
      .descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextFormField))
      .at(index);

  Future<void> enterField(WidgetTester tester, int index, String value) async {
    await tester.ensureVisible(field(index));
    await tester.pumpAndSettle();
    await tester.enterText(field(index), value);
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Resource'));
    await tester.pumpAndSettle();
  }

  Future<void> enterValidFields(WidgetTester tester) async {
    await enterField(tester, 0, 'Synthetic study guidance');
    await enterField(tester, 1, '');
    await enterField(tester, 2, 'Synthetic guidance for a university project.');
  }

  Future<void> submitForm(WidgetTester tester) async {
    final button = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(ElevatedButton, 'Add Resource'),
    );
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('UTF-16 limits reject text that still fits the grapheme counters',
      (tester) async {
    final submissions = <SupportResource>[];
    await pumpResources(tester, submissions);
    await openForm(tester);
    // Emoji count as one grapheme but use two UTF-16 units.
    final cases = [
      (
        index: 0,
        value: '😀' * 61,
        error: 'Use 120 characters or fewer for the title.'
      ),
      (
        index: 1,
        value: 'https://example.test/${'😀' * 1024}',
        error: 'Use 2,048 characters or fewer for the link.'
      ),
      (
        index: 2,
        value: '😀' * 2501,
        error: 'Use 5,000 characters or fewer for the description.'
      ),
    ];
    for (final testCase in cases) {
      await enterValidFields(tester);
      await enterField(tester, testCase.index, testCase.value);
      expect(
          tester.widget<TextFormField>(field(testCase.index)).controller!.text,
          testCase.value);
      await submitForm(tester);
      expect(find.text(testCase.error), findsOneWidget);
      expect(submissions, isEmpty);
      expect(find.text('Add Support Resource'), findsOneWidget);
    }
  });

  testWidgets(
      'invalid schemes, embedded credentials and internal spaces never submit',
      (tester) async {
    final submissions = <SupportResource>[];
    await pumpResources(tester, submissions);
    await openForm(tester);
    await enterValidFields(tester);
    for (final link in [
      'http://example.test/help',
      'ftp://example.test/help',
      'https://demo:synthetic@example.test/help',
      'https://demo@example.test/help',
      'https://example.test/path with space',
      'https://example.test /help',
    ]) {
      await enterField(tester, 1, link);
      await submitForm(tester);
      expect(find.text('Enter an HTTPS link, such as https://example.com.'),
          findsOneWidget);
      expect(submissions, isEmpty);
    }
  });

  testWidgets(
      'blank links remain optional and valid HTTPS preserves draft or published state',
      (tester) async {
    final submissions = <SupportResource>[];
    await pumpResources(tester, submissions);
    final cases = [
      (link: '  ', published: false),
      (
        link: '  https://example.test/help?topic=study#support  ',
        published: true
      ),
    ];
    for (final testCase in cases) {
      await openForm(tester);
      await enterValidFields(tester);
      await enterField(tester, 1, testCase.link);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isFalse);
      if (testCase.published) {
        await tester.ensureVisible(find.byType(SwitchListTile));
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        expect(find.text('Visible to students.'), findsOneWidget);
      }
      final previousCount = submissions.length;
      await submitForm(tester);
      expect(submissions.length, previousCount + 1);
      expect(submissions.last.title, 'Synthetic study guidance');
      expect(submissions.last.description,
          'Synthetic guidance for a university project.');
      expect(submissions.last.link, testCase.link.trim());
      expect(submissions.last.published, testCase.published);
      expect(find.byType(AlertDialog), findsNothing);
    }
  });
}
