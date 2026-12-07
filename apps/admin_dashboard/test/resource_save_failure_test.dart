import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';
import 'package:mindcare_admin/shared/admin_models.dart';

import 'helpers/fake_admin_auth.dart';

void main() {
  testWidgets('a failed resource save gives feedback and allows retry',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const existing = SupportResource(
      id: 'demo',
      title: 'Study support',
      description: 'Synthetic study guidance.',
      category: 'Stress Management',
      updatedDateLabel: 'Today',
    );
    final attempts = <SupportResource>[];
    final firstSave = Completer<void>();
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
      watchResources: () => Stream.value([existing]),
      saveResource: (resource) {
        attempts.add(resource);
        return attempts.length == 1 ? firstSave.future : Future<void>.value();
      },
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Support Resources').first);
    await tester.pumpAndSettle();

    Future<void> submitEdit() async {
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextFormField).first, 'Updated study support');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
    }

    await submitEdit();
    expect(attempts, hasLength(1));
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Edit'))
            .onPressed,
        isNull);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Delete'))
            .onPressed,
        isNull);

    firstSave.completeError(StateError('Synthetic write failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not confirm the resource change.'), findsOneWidget);
    expect(find.textContaining('Study support'), findsOneWidget);
    expect(find.text('Support resource updated.'), findsNothing);
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Edit'))
            .onPressed,
        isNotNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await submitEdit();
    expect(attempts, hasLength(2));
    expect(attempts.last.id, existing.id);
    expect(attempts.last.title, 'Updated study support');
    expect(find.text('Support resource updated.'), findsOneWidget);
  });
}
