import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/app/admin_app.dart';
import 'package:mindcare_admin/features/auth/admin_auth.dart';
import 'package:mindcare_admin/features/notifications/admin_notifications_dialog.dart';
import 'package:mindcare_admin/features/settings/admin_settings_screen.dart';
import 'package:mindcare_admin/shared/admin_models.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'helpers/fake_admin_auth.dart';
import 'helpers/fake_admin_notifications.dart';

AdminNotification update(
    {String id = 'update-1', String type = 'account', bool isRead = false}) {
  return AdminNotification(
    id: id,
    type: type,
    targetId: 'target-1',
    isRead: isRead,
    title: 'Stored private title',
    body: 'Stored private body',
    createdAt: DateTime.utc(2026, 12, 7),
  );
}

void main() {
  const owner = 'uid-admin@example.test';

  Future<TestFirebaseAuth> pumpApp(
      WidgetTester tester, TestAdminNotifications service,
      {TestAdminPush? push}) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final user =
        TestUser(testAdminEmail, isAdmin: true, displayName: 'Demo Admin');
    final firebaseAuth = TestFirebaseAuth(user);
    addTearDown(firebaseAuth.close);
    addTearDown(service.close);
    if (push != null) addTearDown(push.close);
    await tester.pumpWidget(MindCareAdminApp(
      auth: AdminAuth(firebaseAuth),
      notifications: service,
      push: push,
      projectId: 'demo-admin-test',
      loadUsers: () async => [],
      setAccountStatus: (_, __) async {},
      createCounsellor: (_, __, ___) async => true,
      watchActivity: () => Stream.value(<ActivityItem>[]).asBroadcastStream(),
      watchResources: () =>
          Stream.value(<SupportResource>[]).asBroadcastStream(),
    ));
    await tester.pumpAndSettle();
    return firebaseAuth;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  Future<void> openInbox(WidgetTester tester) async {
    final bell = find.byWidgetPredicate((widget) =>
        widget is IconButton &&
        widget.tooltip?.startsWith('Notifications') == true);
    await tester.ensureVisible(bell);
    await tester.tap(bell);
    await tester.pumpAndSettle();
  }

  Future<void> openUpdate(WidgetTester tester, [String id = 'update-1']) async {
    final tile = find.byKey(ValueKey(id));
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  Future<void> changePreference(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
  }

  bool savedSwitch(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  testWidgets('renders only generic admin update types and leaves them unread',
      (tester) async {
    final service = TestAdminNotifications();
    service.items[owner] = [
      update(),
      update(id: 'resource', type: 'resource'),
      update(id: 'private-type', type: 'clinical')
    ];
    await pumpApp(tester, service);
    expect(find.byTooltip('Notifications: unread updates'), findsOneWidget);
    await openInbox(tester);
    expect(find.text('Latest 100 updates'), findsOneWidget);
    expect(find.text('Account update'), findsOneWidget);
    expect(find.text('Resource update'), findsOneWidget);
    expect(find.byKey(const ValueKey('private-type')), findsNothing);
    expect(find.textContaining('Stored private'), findsNothing);
    expect(service.watchedUids.toSet(), {owner});
    expect(service.readWrites, isEmpty);
  });

  testWidgets('retries an inbox load failure without exposing service details',
      (tester) async {
    final service = TestAdminNotifications()
      ..listError = StateError('Private permission details');
    await pumpApp(tester, service);
    await openInbox(tester);
    expect(find.text('Could not load notifications.'), findsOneWidget);
    expect(find.textContaining('Private permission'), findsNothing);
    service.listError = null;
    await tapText(tester, 'Retry notifications');
    expect(find.text('No notifications yet.'), findsOneWidget);
    await tapText(tester, 'Close notifications');
    expect(
        find.text(
            'Notifications could not be loaded. Open Notifications to retry.'),
        findsNothing);
  });

  testWidgets('waits for inbox loading and shows empty for unsupported types',
      (tester) async {
    final completion = Completer<void>();
    final service = TestAdminNotifications()..pendingList = completion.future;
    service.items[owner] = [update(type: 'unsupported')];
    await pumpApp(tester, service);
    await openInbox(tester);
    expect(find.text('Loading notifications...'), findsOneWidget);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet.'), findsOneWidget);
    expect(find.byTooltip('Notifications: unread updates'), findsNothing);
  });

  for (final type in ['account', 'resource']) {
    testWidgets(
        'marks a $type update read before opening the current management list',
        (tester) async {
      final completion = Completer<void>();
      final service = TestAdminNotifications()..pendingRead = completion.future;
      service.items[owner] = [update(type: type)];
      await pumpApp(tester, service);
      await openInbox(tester);
      await openUpdate(tester);
      expect(find.byType(AdminNotificationsDialog), findsOneWidget);
      expect(
          tester
              .widget<ListTile>(find.byKey(const ValueKey('update-1')))
              .enabled,
          isFalse);
      expect(service.readWrites, [(uid: owner, id: 'update-1')]);
      completion.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AdminNotificationsDialog), findsNothing);
      expect(find.text(type == 'account' ? 'All users' : 'All resources'),
          findsOneWidget);
      expect(service.items[owner]!.single.isRead, isTrue);
      expect(find.byTooltip('Notifications: unread updates'), findsNothing);
    });
  }

  testWidgets('keeps a failed read in the dialog and retries the same update',
      (tester) async {
    final service = TestAdminNotifications()
      ..readError = StateError('Private write details');
    service.items[owner] = [update()];
    await pumpApp(tester, service);
    await openInbox(tester);
    await openUpdate(tester);
    expect(
        find.text('Could not open this update. Please retry.'), findsOneWidget);
    expect(find.textContaining('Private write'), findsNothing);
    expect(service.items[owner]!.single.isRead, isFalse);
    service.readError = null;
    await openUpdate(tester);
    expect(service.readWrites,
        [(uid: owner, id: 'update-1'), (uid: owner, id: 'update-1')]);
    expect(find.text('All users'), findsOneWidget);
  });

  testWidgets('ignores an invalid stored ID instead of sending a read request',
      (tester) async {
    final service = TestAdminNotifications();
    service.items[owner] = [update(id: '../invalid')];
    await pumpApp(tester, service);
    await openInbox(tester);
    await openUpdate(tester, '../invalid');
    expect(service.readWrites, isEmpty);
    expect(find.byType(AdminNotificationsDialog), findsOneWidget);
  });

  testWidgets(
      'waits for the confirmed preference rather than a queued or acknowledged write',
      (tester) async {
    final completion = Completer<void>();
    final service = TestAdminNotifications()
      ..pendingPreferenceSave = completion.future
      ..autoEmitPreference = false;
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    expect(push.enableCalls, 0);
    await changePreference(tester);
    expect(service.preferenceWrites, [(uid: owner, enabled: true)]);
    expect(savedSwitch(tester), isFalse);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull);
    expect(find.textContaining('Device registered.'), findsNothing);
    completion.complete();
    await tester.pumpAndSettle();
    expect(savedSwitch(tester), isFalse);
    expect(find.textContaining('Device registered.'), findsNothing);
    service.emitPreference(owner, true);
    await tester.pumpAndSettle();
    expect(savedSwitch(tester), isTrue);
    expect(
        find.text(
            'Device registered. Delivery depends on browser permission and server configuration.'),
        findsOneWidget);
    expect(push.enableCalls, 1);
    await tapText(tester, 'Dashboard');
    await tapText(tester, 'System Settings');
    expect(savedSwitch(tester), isTrue);
  });

  testWidgets(
      'keeps a failed preference unchanged and retries the requested setup',
      (tester) async {
    final service = TestAdminNotifications()
      ..preferenceSaveError = StateError('Private preference error');
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    await changePreference(tester);
    expect(savedSwitch(tester), isFalse);
    expect(find.textContaining('Private preference'), findsNothing);
    expect(
        find.text(
            'Could not complete notification setup. Check the saved preference and retry.'),
        findsOneWidget);
    service.preferenceSaveError = null;
    await tapText(tester, 'Retry notification setup');
    expect(savedSwitch(tester), isTrue);
    expect(service.preferenceWrites.length, 2);
  });

  testWidgets(
      'accepts a later saved preference change after an earlier write was confirmed',
      (tester) async {
    final service = TestAdminNotifications();
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    await changePreference(tester);
    expect(savedSwitch(tester), isTrue);
    service.emitPreference(owner, false);
    await tester.pumpAndSettle();
    expect(savedSwitch(tester), isFalse);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNotNull);
    expect(find.textContaining('Device registered.'), findsNothing);
    await changePreference(tester);
    expect(savedSwitch(tester), isTrue);
    expect(service.preferenceWrites.length, 2);
  });

  testWidgets('retries a failed saved preference load', (tester) async {
    final service = TestAdminNotifications()
      ..preferenceLoadError = StateError('Private preference load');
    service.preferences[owner] = true;
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    expect(find.text('Could not load your saved preference.'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    service.preferenceLoadError = null;
    await tapText(tester, 'Retry preference');
    expect(savedSwitch(tester), isTrue);
    expect(push.refreshCalls, 1);
    expect(push.enableCalls, 0);
  });

  for (final status in [
    PushSetupStatus.permissionDenied,
    PushSetupStatus.inAppOnly
  ]) {
    testWidgets('stores the explicit preference but reports $status honestly',
        (tester) async {
      final service = TestAdminNotifications();
      final push = TestAdminPush()..status = status;
      await pumpApp(tester, service, push: push);
      await tapText(tester, 'System Settings');
      await changePreference(tester);
      expect(savedSwitch(tester), isTrue);
      expect(service.preferences[owner], isTrue);
      expect(find.textContaining('Device registered.'), findsNothing);
      expect(
          find.text(status == PushSetupStatus.permissionDenied
              ? 'Preference saved. Browser permission is denied; use in-app notifications.'
              : 'Preference saved. Device delivery is unavailable here; use in-app notifications.'),
          findsOneWidget);
    });
  }

  testWidgets('retains opt-out and retries a failed device cleanup',
      (tester) async {
    final service = TestAdminNotifications();
    service.preferences[owner] = true;
    final push = TestAdminPush()
      ..disableError = StateError('Private cleanup error');
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    await changePreference(tester);
    expect(savedSwitch(tester), isFalse);
    expect(find.textContaining('Private cleanup'), findsNothing);
    push.disableError = null;
    await tapText(tester, 'Retry notification setup');
    expect(push.disableCalls, 2);
    expect(
        find.text(
            'Device notifications disabled. In-app updates remain available.'),
        findsOneWidget);
  });

  for (final change in ['account', 'claim']) {
    testWidgets(
        'closes the inbox on a $change change and ignores its late read',
        (tester) async {
      final completion = Completer<void>();
      final service = TestAdminNotifications()..pendingRead = completion.future;
      service.items[owner] = [update()];
      final firebaseAuth = await pumpApp(tester, service);
      await openInbox(tester);
      await openUpdate(tester);
      if (change == 'account') {
        firebaseAuth.emitUser(TestUser('second@example.test',
            isAdmin: true, displayName: 'Second Admin'));
      } else {
        (firebaseAuth.currentUser! as TestUser).isAdmin = false;
        firebaseAuth.emitCurrentUser();
      }
      await tester.pumpAndSettle();
      expect(find.byType(AdminNotificationsDialog), findsNothing);
      completion.complete();
      await tester.pumpAndSettle();
      expect(find.text('All users'), findsNothing);
      expect(find.text(change == 'account' ? 'Second Admin' : 'Admin Login'),
          findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'does not save a preference after an awaited permission and $change change',
        (tester) async {
      final completion = Completer<void>();
      final service = TestAdminNotifications();
      final push = TestAdminPush()..pendingEnable = completion.future;
      final firebaseAuth = await pumpApp(tester, service, push: push);
      await tapText(tester, 'System Settings');
      await changePreference(tester);
      if (change == 'account') {
        firebaseAuth.emitUser(TestUser('second@example.test', isAdmin: true));
      } else {
        (firebaseAuth.currentUser! as TestUser).isAdmin = false;
        firebaseAuth.emitCurrentUser();
      }
      await tester.pumpAndSettle();
      completion.complete();
      await tester.pumpAndSettle();
      expect(service.preferenceWrites, isEmpty);
      expect(find.textContaining('Preference saved.'), findsNothing);
    });
  }

  testWidgets(
      'rechecks the admin claim after permission even before an Auth stream update',
      (tester) async {
    final completion = Completer<void>();
    final service = TestAdminNotifications();
    final push = TestAdminPush()..pendingEnable = completion.future;
    final firebaseAuth = await pumpApp(tester, service, push: push);
    await tapText(tester, 'System Settings');
    await changePreference(tester);
    (firebaseAuth.currentUser! as TestUser).isAdmin = false;
    completion.complete();
    await tester.pumpAndSettle();
    expect(service.preferenceWrites, isEmpty);
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets('rechecks the admin claim before marking an update read',
      (tester) async {
    final service = TestAdminNotifications();
    service.items[owner] = [update()];
    final firebaseAuth = await pumpApp(tester, service);
    await openInbox(tester);
    (firebaseAuth.currentUser! as TestUser).isAdmin = false;
    await openUpdate(tester);
    expect(service.readWrites, isEmpty);
    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.byType(AdminNotificationsDialog), findsNothing);
  });

  testWidgets(
      'a pending notification click leaves the open resource form intact',
      (tester) async {
    final service = TestAdminNotifications();
    service.items[owner] = [update(type: 'resource')];
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    await tapText(tester, 'Support Resources');
    await tapText(tester, 'Add Resource');
    await tester.enterText(
        find.byType(TextFormField).first, 'Unsaved resource draft');
    push.openedIds.add('update-1');
    await tester.pumpAndSettle();
    expect(find.text('Add Support Resource'), findsOneWidget);
    expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'Unsaved resource draft');
    expect(find.byType(AdminNotificationsDialog), findsNothing);
    expect(service.readWrites, isEmpty);
    await tapText(tester, 'Cancel');
    await openInbox(tester);
    await openUpdate(tester);
    expect(service.readWrites, [(uid: owner, id: 'update-1')]);
    expect(find.text('All resources'), findsOneWidget);
  });

  testWidgets(
      'accepts only bounded opaque push IDs and never routes automatically',
      (tester) async {
    final service = TestAdminNotifications();
    final push = TestAdminPush();
    await pumpApp(tester, service, push: push);
    for (final id in ['', '../other', 'x' * 129, 'bad id']) {
      push.openedIds.add(id);
    }
    await tester.pumpAndSettle();
    expect(find.text('An update is available. Open Notifications to view it.'),
        findsNothing);
    push.openedIds.add('valid_id-1');
    push.openedIds.add('valid_id-1');
    await tester.pumpAndSettle();
    expect(find.text('An update is available. Open Notifications to view it.'),
        findsOneWidget);
    expect(find.byType(AdminNotificationsDialog), findsNothing);
    expect(service.readWrites, isEmpty);
  });

  testWidgets(
      'initial push only offers manual inbox entry and SDK refresh never prompts',
      (tester) async {
    final service = TestAdminNotifications();
    service.preferences[owner] = true;
    final push = TestAdminPush()..initialId = 'valid_id-1';
    final firebaseAuth = await pumpApp(tester, service, push: push);
    expect(find.text('An update is available. Open Notifications to view it.'),
        findsOneWidget);
    expect(push.enableCalls, 0);
    expect(push.refreshCalls, 1);
    push.deviceIds.add('installation-a');
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, ['installation-a']);
    service.emitPreference(owner, false);
    await tester.pumpAndSettle();
    push.deviceIds.add('installation-b');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, ['installation-a']);
    expect(push.refreshCalls, 1);
    expect(push.enableCalls, 0);
    firebaseAuth.emitUser(null);
    await tester.pumpAndSettle();
    push.deviceIds.add('installation-c');
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, ['installation-a']);
  });

  testWidgets('logs out even when device cleanup fails', (tester) async {
    final service = TestAdminNotifications();
    final push = TestAdminPush()
      ..disableError = StateError('Private cleanup error');
    final firebaseAuth = await pumpApp(tester, service, push: push);
    await tapText(tester, 'Logout');
    expect(push.disableCalls, 1);
    expect(firebaseAuth.currentUser, isNull);
    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.textContaining('Private cleanup'), findsNothing);
  });

  testWidgets('does not refresh or repeat device cleanup while logging out',
      (tester) async {
    final completion = Completer<void>();
    final service = TestAdminNotifications();
    service.preferences[owner] = true;
    final push = TestAdminPush()..pendingDisable = completion.future;
    final firebaseAuth = await pumpApp(tester, service, push: push);
    await tapText(tester, 'Logout');
    await tapText(tester, 'Logout');
    push.deviceIds.add('installation-during-logout');
    service.emitPreference(owner, true);
    await tester.pumpAndSettle();
    expect(push.disableCalls, 1);
    expect(push.refreshCalls, 1);
    expect(push.refreshedDeviceIds, isEmpty);
    completion.complete();
    await tester.pumpAndSettle();
    expect(firebaseAuth.currentUser, isNull);
    expect(find.text('Admin Login'), findsOneWidget);
  });

  testWidgets(
      'ignores a late device event when its account verification changes',
      (tester) async {
    final service = TestAdminNotifications();
    service.preferences[owner] = true;
    final push = TestAdminPush();
    final firebaseAuth = await pumpApp(tester, service, push: push);
    final admin = firebaseAuth.currentUser! as TestUser;
    admin.tokenWait = Completer<void>();
    push.deviceIds.add('old-installation');
    await tester.pumpAndSettle();
    firebaseAuth.emitUser(TestUser('second@example.test', isAdmin: true));
    await tester.pumpAndSettle();
    admin.tokenWait!.complete();
    await tester.pumpAndSettle();
    expect(push.refreshedDeviceIds, isEmpty);
    expect(service.watchedPreferenceUids.last, 'uid-second@example.test');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'resets an in-place settings identity before an old enable returns',
      (tester) async {
    final completion = Completer<void>();
    final user = TestUser(testAdminEmail, isAdmin: true);
    final firebaseAuth = TestFirebaseAuth(user);
    final auth = AdminAuth(firebaseAuth);
    final service = TestAdminNotifications();
    final push = TestAdminPush()..pendingEnable = completion.future;
    addTearDown(firebaseAuth.close);
    addTearDown(service.close);
    addTearDown(push.close);
    Widget settings(String uid) => MaterialApp(
            home: Scaffold(
          body: SingleChildScrollView(
              child: AdminSettingsScreen(
            uid: uid,
            auth: auth,
            onOpenAccount: () {},
            useEmulators: true,
            projectId: 'demo-test',
            notifications: service,
            push: push,
          )),
        ));
    await tester.pumpWidget(settings(owner));
    await tester.pumpAndSettle();
    await changePreference(tester);
    final second = TestUser('second@example.test', isAdmin: true);
    firebaseAuth.emitUser(second);
    await tester.pumpWidget(settings(second.uid));
    await tester.pumpAndSettle();
    completion.complete();
    await tester.pumpAndSettle();
    expect(service.preferenceWrites, isEmpty);
    expect(savedSwitch(tester), isFalse);
    expect(service.watchedPreferenceUids.last, second.uid);
  });

  for (final section in ['settings', 'inbox']) {
    testWidgets(
        '$section remains usable with large text and a small keyboard viewport',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final firebaseAuth =
          TestFirebaseAuth(TestUser(testAdminEmail, isAdmin: true));
      final auth = AdminAuth(firebaseAuth);
      final service = TestAdminNotifications();
      final push = TestAdminPush()..status = PushSetupStatus.inAppOnly;
      service.items[owner] = [
        update(),
        update(id: 'resource', type: 'resource')
      ];
      addTearDown(firebaseAuth.close);
      addTearDown(service.close);
      addTearDown(push.close);
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Builder(builder: (context) {
          if (section == 'settings') {
            return SingleChildScrollView(
                child: AdminSettingsScreen(
              uid: owner,
              auth: auth,
              onOpenAccount: () {},
              useEmulators: true,
              projectId: 'demo-admin-test',
              notifications: service,
              push: push,
            ));
          }
          return TextButton(
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AdminNotificationsDialog(
                      service: service, uid: owner, auth: auth)),
              child: const Text('Open inbox'));
        }),
      )));
      await tester.pumpAndSettle();
      if (section == 'settings') {
        await changePreference(tester);
        expect(savedSwitch(tester), isTrue);
        expect(service.preferenceWrites, [(uid: owner, enabled: true)]);
      } else {
        await tapText(tester, 'Open inbox');
        await tapText(tester, 'Close notifications');
        expect(find.byType(AdminNotificationsDialog), findsNothing);
        expect(find.text('Open inbox'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
