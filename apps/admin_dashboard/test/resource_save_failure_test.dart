import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';
import 'package:mindcare_admin/shared/admin_models.dart';

import 'helpers/fake_admin_auth.dart';

const existingResource = SupportResource(
  id: 'demo',
  title: 'Study support',
  description: 'Synthetic study guidance.',
  category: 'Stress Management',
  updatedDateLabel: 'Today',
);
const draftError =
    'Could not save this resource. Your entries are still here; please retry.';

Future<TestFirebaseAuth> pumpResources(
  WidgetTester tester, {
  required Future<void> Function(SupportResource) save,
  Future<void> Function(SupportResource)? delete,
}) async {
  tester.view.physicalSize = const Size(1440, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final firebaseAuth = TestFirebaseAuth(
    TestUser(testAdminEmail, isAdmin: true, displayName: 'Demo Admin'),
  );
  addTearDown(firebaseAuth.close);
  await tester.pumpWidget(MindCareAdminApp(
    auth: AdminAuth(firebaseAuth),
    loadUsers: () async => [],
    watchActivity: () => Stream.value([]),
    setAccountStatus: (_, __) async {},
    createCounsellor: (_, __, ___) async => true,
    watchResources: () => Stream.value([existingResource]),
    saveResource: save,
    deleteResource: delete,
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Support Resources').first);
  await tester.pumpAndSettle();
  return firebaseAuth;
}

Finder field(int index) => find
    .descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextFormField))
    .at(index);

Future<void> openEdit(WidgetTester tester) async {
  await tester.tap(find.text('Edit'));
  await tester.pumpAndSettle();
}

Future<void> enterDraft(WidgetTester tester) async {
  await tester.enterText(field(0), 'Updated study support');
  await tester.enterText(field(1), 'https://example.test/study');
  await tester.enterText(field(2), 'Updated synthetic guidance for students.');
  await tester.tap(find.byType(SwitchListTile));
  await tester.pumpAndSettle();
}

void expectDraft(WidgetTester tester) {
  expect(tester.widget<TextFormField>(field(0)).controller!.text,
      'Updated study support');
  expect(tester.widget<TextFormField>(field(1)).controller!.text,
      'https://example.test/study');
  expect(tester.widget<TextFormField>(field(2)).controller!.text,
      'Updated synthetic guidance for students.');
  expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
}

void main() {
  testWidgets(
      'edit waits for confirmation and retries the complete failed draft',
      (tester) async {
    final attempts = <SupportResource>[];
    final firstSave = Completer<void>();
    final retrySave = Completer<void>();
    await pumpResources(tester, save: (resource) {
      attempts.add(resource);
      return attempts.length == 1 ? firstSave.future : retrySave.future;
    });
    await openEdit(tester);
    await enterDraft(tester);
    final submit = tester
        .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Save Changes'))
        .onPressed!;
    submit();
    submit();
    await tester.pumpAndSettle();

    expect(attempts, hasLength(1));
    expect(find.text('Update Support Resource'), findsOneWidget);
    expectDraft(tester);
    expect(tester.widget<TextFormField>(field(0)).enabled, isFalse);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Saving resource…'))
            .onPressed,
        isNull);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Delete'))
            .onPressed,
        isNull);

    firstSave.completeError(StateError('Synthetic write failure'));
    await tester.pumpAndSettle();
    expect(find.text(draftError), findsOneWidget);
    expect(find.text('Could not confirm the resource change.'), findsOneWidget);
    expect(find.text('Support resource updated.'), findsNothing);
    expectDraft(tester);
    expect(tester.widget<TextFormField>(field(0)).enabled, isTrue);

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text(draftError), findsNothing);
    expect(attempts, hasLength(2));
    expect(attempts.last.id, existingResource.id);
    expect(attempts.last.title, attempts.first.title);
    expect(attempts.last.description, attempts.first.description);
    expect(attempts.last.category, attempts.first.category);
    expect(attempts.last.link, attempts.first.link);
    expect(attempts.last.published, isTrue);
    retrySave.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Support resource updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add failure preserves the draft and closes after retry succeeds',
      (tester) async {
    final attempts = <SupportResource>[];
    await pumpResources(tester, save: (resource) async {
      attempts.add(resource);
      if (attempts.length == 1) throw StateError('Synthetic write failure');
    });
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add Resource'));
    await tester.pumpAndSettle();
    await enterDraft(tester);
    final add = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Add Resource'));
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text(draftError), findsOneWidget);
    expectDraft(tester);
    expect(attempts.single.id, isEmpty);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(attempts, hasLength(2));
    expect(attempts.last.published, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Support resource added.'), findsOneWidget);
  });

  testWidgets('cancel discards an unsent form without writing a resource',
      (tester) async {
    var attempts = 0;
    await pumpResources(tester, save: (_) async {
      attempts++;
    });
    await openEdit(tester);
    await enterDraft(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expectDraft(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(attempts, 0);
    expect(find.byType(AlertDialog), findsNothing);
    await openEdit(tester);
    expect(tester.widget<TextFormField>(field(0)).controller!.text,
        existingResource.title);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse);
  });

  testWidgets('closing a pending form safely handles its eventual failure',
      (tester) async {
    final pending = Completer<void>();
    await pumpResources(tester, save: (_) => pending.future);
    await openEdit(tester);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('does not cancel a save already sent'),
        findsOneWidget);
    await tester.tap(find.text('Close form'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    pending.completeError(StateError('Synthetic write failure'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Could not confirm the resource change.'), findsOneWidget);
    expect(find.text('Support resource updated.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'account switch clears a pending draft and ignores old save success',
      (tester) async {
    final pending = Completer<void>();
    final auth = await pumpResources(tester, save: (_) => pending.future);
    await openEdit(tester);
    await enterDraft(tester);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    auth.emitUser(TestUser('second@example.test',
        isAdmin: true, displayName: 'Second Admin'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Updated study support'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Support resource updated.'), findsNothing);
    expect(find.text('Could not confirm the resource change.'), findsNothing);
    await tester.tap(find.text('Support Resources').first);
    await tester.pumpAndSettle();
    await openEdit(tester);
    expect(tester.widget<TextFormField>(field(0)).controller!.text,
        existingResource.title);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'revoked admin claim closes a pending form without success feedback',
      (tester) async {
    final pending = Completer<void>();
    final auth = await pumpResources(tester, save: (_) => pending.future);
    await openEdit(tester);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    (auth.currentUser as TestUser).isAdmin = false;
    // Check access again even without a preceding account event.
    pending.complete();
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Support resource updated.'), findsNothing);
    expect(find.text('Sign In'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delete confirmation awaits failure and permits a safe retry',
      (tester) async {
    final pending = Completer<void>();
    var deletes = 0;
    await pumpResources(tester, save: (_) async {}, delete: (_) {
      deletes++;
      return deletes == 1 ? pending.future : Future<void>.value();
    });
    Future<void> confirmDelete() async {
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    await confirmDelete();
    expect(deletes, 1);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Delete'))
            .onPressed,
        isNull);
    pending.completeError(StateError('Synthetic deletion failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not confirm the resource change.'), findsOneWidget);
    expect(find.text(existingResource.title), findsOneWidget);
    expect(find.text('Support resource deleted.'), findsNothing);
    await confirmDelete();
    expect(deletes, 2);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Support resource deleted.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
