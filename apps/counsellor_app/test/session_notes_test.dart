import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_counsellor/app/app.dart';
import 'package:mindcare_counsellor/features/session_notes/screens/session_notes_screen.dart';

import 'test_auth.dart';
import 'test_messaging.dart';

void main() {
  SessionNote savedNote(String sessionId, String summary,
      {String owner = 'counsellor-1', String followUpPlan = ''}) {
    return SessionNote(
      sessionId: sessionId,
      counsellorId: owner,
      summary: summary,
      followUpPlan: followUpPlan,
      updatedAt: DateTime.utc(2026, 12, 7, 8),
    );
  }

  Widget noteApp(TestMindCareMessaging messaging, SessionBooking booking,
      {UserProfile? profile}) {
    return MaterialApp(
        home: Scaffold(
            body: SessionNotesScreen(
      key: const ValueKey('notes-under-test'),
      booking: booking,
      profile: profile ?? counsellorProfile(),
      messaging: messaging,
      onViewCalendar: () {},
    )));
  }

  Future<void> openNotes(WidgetTester tester, TestMindCareMessaging messaging,
      {SessionBooking? booking, UserProfile? profile}) async {
    addTearDown(messaging.close);
    await tester.pumpWidget(noteApp(
        messaging, booking ?? testSession(status: 'scheduled'),
        profile: profile));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();
  }

  String currentDraft(WidgetTester tester) {
    return tester
        .widget<TextFormField>(find.byKey(const ValueKey('note-summary')))
        .controller!
        .text;
  }

  String followUpDraft(WidgetTester tester) {
    return tester
        .widget<TextFormField>(find.byKey(const ValueKey('note-follow-up')))
        .controller!
        .text;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openNotesInApp(
      WidgetTester tester, TestMindCareMessaging messaging) async {
    final auth = TestMindCareAuth(
        currentUid: 'counsellor-1', profile: counsellorProfile());
    messaging.sessions = [testSession(status: 'scheduled')];
    addTearDown(auth.close);
    addTearDown(messaging.close);
    await tester
        .pumpWidget(MindCareCounsellorApp(auth: auth, messaging: messaging));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View schedule'));
    await tester.tap(find.text('View schedule'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Session notes'));
    await tester.tap(find.text('Session notes'));
    await tester.pumpAndSettle();
  }

  testWidgets('waits for the selected session note and opens an empty editor',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingNoteLoad = completion.future;
    addTearDown(messaging.close);
    await tester
        .pumpWidget(noteApp(messaging, testSession(status: 'scheduled')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('note-summary')), findsNothing);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('No saved note yet.'), findsOneWidget);
    expect(currentDraft(tester), isEmpty);
    expect(messaging.watchedNoteIds, ['session-a12']);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Save note'))
            .onPressed,
        isNull);
  });

  testWidgets('loads saved notes and retries a safe load error',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..noteLoadError = StateError('Private backend details');
    messaging.notes['session-a12'] =
        savedNote('session-a12', 'Previously saved summary.');
    await openNotes(tester, messaging);
    expect(
        find.text('Could not load this session note. Check access and retry.'),
        findsOneWidget);
    expect(find.textContaining('Private backend'), findsNothing);
    expect(find.byKey(const ValueKey('note-summary')), findsNothing);

    messaging.noteLoadError = null;
    await tester.ensureVisible(find.text('Retry note'));
    await tester.tap(find.text('Retry note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Previously saved summary.');
    expect(find.textContaining('Last saved:'), findsOneWidget);
  });

  testWidgets(
      'preserves a failed draft and saves it under the same session ID on retry',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..noteSaveError = StateError('Unavailable');
    await openNotes(tester, messaging);
    await tester.enterText(find.byKey(const ValueKey('note-summary')),
        '  Agreed a follow-up session.  ');
    await save(tester);

    expect(currentDraft(tester), '  Agreed a follow-up session.  ');
    expect(
        find.text(
            'Could not confirm the save. Your draft is still here; please retry.'),
        findsOneWidget);
    messaging.noteSaveError = null;
    await save(tester);

    expect(messaging.savedNoteIds, ['session-a12', 'session-a12']);
    expect(messaging.savedSummaries,
        ['Agreed a follow-up session.', 'Agreed a follow-up session.']);
    expect(currentDraft(tester), 'Agreed a follow-up session.');
    expect(find.text('Note saved.'), findsOneWidget);
    expect(find.text('Unsaved changes on this device.'), findsNothing);
  });

  testWidgets('waits for confirmed note data before showing a successful save',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingNoteSave = completion.future
      ..autoEmitNotes = false;
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'A pending note.');
    await save(tester);
    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: find.byKey(const ValueKey('note-summary')),
                matching: find.byType(EditableText)))
            .readOnly,
        isTrue);
    expect(messaging.savedNoteIds, ['session-a12']);
    expect(find.text('Note saved.'), findsNothing);

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for the saved note to refresh.'), findsOneWidget);
    expect(find.text('Note saved.'), findsNothing);

    messaging.emitNote(
        'session-a12', savedNote('session-a12', 'A pending note.'));
    await tester.pumpAndSettle();
    expect(find.text('Note saved.'), findsOneWidget);
    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: find.byKey(const ValueKey('note-summary')),
                matching: find.byType(EditableText)))
            .readOnly,
        isFalse);
  });

  testWidgets(
      'recognizes a late confirmation after a save acknowledgement failed',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..noteSaveError = StateError('Acknowledgement lost');
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'A confirmed late note.');
    await save(tester);
    messaging.emitNote(
        'session-a12', savedNote('session-a12', 'A confirmed late note.'));
    await tester.pumpAndSettle();

    expect(find.text('Note saved.'), findsOneWidget);
    expect(
        find.text(
            'Could not confirm the save. Your draft is still here; please retry.'),
        findsNothing);
    expect(currentDraft(tester), 'A confirmed late note.');
  });

  testWidgets(
      'does not overwrite a dirty draft when a different saved note arrives',
      (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.notes['session-a12'] =
        savedNote('session-a12', 'Original saved summary.');
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'My unfinished draft.');

    messaging.emitNote(
        'session-a12', savedNote('session-a12', 'Updated on another device.'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'My unfinished draft.');
    expect(
        find.text(
            'The saved note changed while you were editing. Your draft is unchanged.'),
        findsOneWidget);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Save note'))
            .onPressed,
        isNull);

    await tester.ensureVisible(find.text('Keep my draft'));
    await tester.tap(find.text('Keep my draft'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'My unfinished draft.');
    await save(tester);
    expect(messaging.savedSummaries, ['My unfinished draft.']);
    expect(find.text('Note saved.'), findsOneWidget);
  });

  testWidgets(
      'offers an explicit choice to replace the draft with the saved note',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'My draft.');
    messaging.emitNote(
        'session-a12', savedNote('session-a12', 'New saved summary.'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Use saved note'));
    await tester.tap(find.text('Use saved note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'New saved summary.');
    expect(find.text('Unsaved changes on this device.'), findsNothing);
    expect(messaging.savedNoteIds, isEmpty);
  });

  testWidgets(
      'clears the old draft and ignores a late save when the session changes',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingNoteSave = completion.future;
    await openNotes(tester, messaging);
    await tester.enterText(find.byKey(const ValueKey('note-summary')),
        'Private draft for session A.');
    await save(tester);

    messaging.notes['session-b08'] =
        savedNote('session-b08', 'Saved summary for session B.');
    await tester.pumpWidget(noteApp(
        messaging,
        testSession(
            id: 'session-b08',
            status: 'scheduled',
            studentAlias: 'Student B08')));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Saved summary for session B.');

    completion.complete();
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Saved summary for session B.');
    expect(find.text('Note saved.'), findsNothing);
    expect(messaging.savedNoteIds, ['session-a12']);
    expect(messaging.watchedNoteIds, ['session-a12', 'session-b08']);
  });

  testWidgets(
      'clears the private draft when assignment or signed-in identity changes',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'A private unsaved draft.');
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')),
        'A private follow-up for the first account.');
    final otherBooking =
        testSession(status: 'scheduled', counsellorId: 'counsellor-2');
    await tester.pumpWidget(noteApp(messaging, otherBooking));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('note-summary')), findsNothing);
    expect(find.byKey(const ValueKey('note-follow-up')), findsNothing);
    expect(
        find.text(
            'Select an assigned counselling session to access its notes.'),
        findsOneWidget);

    messaging.notes['session-a12'] = savedNote(
        'session-a12', 'Second account saved summary.',
        owner: 'counsellor-2', followUpPlan: 'Second account private plan.');
    await tester.pumpWidget(noteApp(messaging, otherBooking,
        profile: counsellorProfile(uid: 'counsellor-2')));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Second account saved summary.');
    expect(followUpDraft(tester), 'Second account private plan.');
    expect(find.text('A private unsaved draft.'), findsNothing);
  });

  for (final invalidField in ['owner', 'session']) {
    testWidgets('rejects a saved note with the wrong $invalidField binding',
        (tester) async {
      final messaging = TestMindCareMessaging();
      messaging.notes['session-a12'] = savedNote(
        invalidField == 'session' ? 'another-session' : 'session-a12',
        'Do not expose this unrelated note.',
        owner: invalidField == 'owner' ? 'counsellor-2' : 'counsellor-1',
      );
      await openNotes(tester, messaging);
      expect(find.text('This note is unavailable for the selected session.'),
          findsOneWidget);
      expect(find.byKey(const ValueKey('note-summary')), findsNothing);
      expect(find.textContaining('Do not expose'), findsNothing);
      expect(messaging.savedNoteIds, isEmpty);
    });
  }

  testWidgets(
      'saves both private fields together and keeps failed drafts for retry',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..noteSaveError = StateError('Permission details');
    messaging.notes['session-a12'] = savedNote(
        'session-a12', 'Original summary.',
        followUpPlan: 'Original private plan.');
    await openNotes(tester, messaging);
    expect(followUpDraft(tester), 'Original private plan.');
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), '  New summary.  ');
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')),
        '  Private agreed next steps.  ');
    await save(tester);
    expect(currentDraft(tester), '  New summary.  ');
    expect(followUpDraft(tester), '  Private agreed next steps.  ');
    expect(find.textContaining('Permission details'), findsNothing);
    messaging.noteSaveError = null;
    await save(tester);
    expect(messaging.savedNoteIds, ['session-a12', 'session-a12']);
    expect(messaging.savedSummaries, ['New summary.', 'New summary.']);
    expect(messaging.savedFollowUpPlans,
        ['Private agreed next steps.', 'Private agreed next steps.']);
    expect(followUpDraft(tester), 'Private agreed next steps.');
    expect(find.text('Note saved.'), findsOneWidget);
  });

  testWidgets('waits for confirmation of both summary and follow-up plan',
      (tester) async {
    final messaging = TestMindCareMessaging()..autoEmitNotes = false;
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'New summary.');
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'New private plan.');
    await save(tester);
    messaging.emitNote('session-a12', savedNote('session-a12', 'New summary.'));
    await tester.pumpAndSettle();
    expect(find.text('Note saved.'), findsNothing);
    expect(followUpDraft(tester), 'New private plan.');
    messaging.emitNote(
        'session-a12',
        savedNote('session-a12', 'New summary.',
            followUpPlan: 'New private plan.'));
    await tester.pumpAndSettle();
    expect(find.text('Note saved.'), findsOneWidget);
    expect(
        find.text(
            'The saved note changed while you were editing. Your draft is unchanged.'),
        findsNothing);
  });

  testWidgets('preserves a follow-up-only draft when the saved plan changes',
      (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.notes['session-a12'] = savedNote('session-a12', 'Same summary.',
        followUpPlan: 'Original plan.');
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'My private plan draft.');
    messaging.emitNote(
        'session-a12',
        savedNote('session-a12', 'Same summary.',
            followUpPlan: 'Changed on another device.'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Same summary.');
    expect(followUpDraft(tester), 'My private plan draft.');
    expect(find.text('Latest saved follow-up plan'), findsOneWidget);
    expect(find.text('Changed on another device.'), findsOneWidget);
    await tapText(tester, 'Keep my draft');
    await save(tester);
    expect(messaging.savedSummaries, ['Same summary.']);
    expect(messaging.savedFollowUpPlans, ['My private plan draft.']);
    expect(find.text('Note saved.'), findsOneWidget);
  });

  testWidgets('explicitly replaces both local fields with the saved version',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'Local summary.');
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'Local private plan.');
    messaging.emitNote(
        'session-a12',
        savedNote('session-a12', 'Saved summary.',
            followUpPlan: 'Saved private plan.'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Use saved note');
    expect(currentDraft(tester), 'Saved summary.');
    expect(followUpDraft(tester), 'Saved private plan.');
    expect(messaging.savedNoteIds, isEmpty);
    expect(find.text('Unsaved changes on this device.'), findsNothing);
  });

  testWidgets('bounds follow-up text and allows an existing plan to be cleared',
      (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.notes['session-a12'] = savedNote('session-a12', 'Saved summary.',
        followUpPlan: 'Plan to clear.');
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'P' * 10001);
    expect(followUpDraft(tester).length, 10000);
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')), '');
    await save(tester);
    expect(messaging.savedSummaries, ['Saved summary.']);
    expect(messaging.savedFollowUpPlans, ['']);
    expect(find.text('Note saved.'), findsOneWidget);
  });

  testWidgets('protects a follow-up-only draft during ordinary navigation',
      (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.notes['session-a12'] = savedNote('session-a12', 'Saved summary.');
    await openNotesInApp(tester, messaging);
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')),
        'Unsaved private follow-up.');
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this session note?'), findsOneWidget);
    await tester.tap(find.text('Stay on note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Saved summary.');
    expect(followUpDraft(tester), 'Unsaved private follow-up.');
  });

  testWidgets('ignores a late save when a session is left and then reopened',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingNoteSave = completion.future
      ..autoEmitNotes = false
      ..noteSaveError = StateError('Old save failure');
    await openNotes(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'Old draft summary.');
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'Old private plan.');
    await save(tester);
    await tester.pumpWidget(noteApp(
        messaging, testSession(id: 'session-b08', status: 'scheduled')));
    await tester.pumpAndSettle();
    await tester
        .pumpWidget(noteApp(messaging, testSession(status: 'scheduled')));
    await tester.pumpAndSettle();
    expect(followUpDraft(tester), isEmpty);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'New local summary.');
    await tester.enterText(
        find.byKey(const ValueKey('note-follow-up')), 'New local plan.');
    completion.complete();
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'New local summary.');
    expect(followUpDraft(tester), 'New local plan.');
    expect(
        find.text(
            'Could not confirm the save. Your draft is still here; please retry.'),
        findsNothing);
  });

  testWidgets('keeps cancelled-session saved notes read-only', (tester) async {
    final messaging = TestMindCareMessaging();
    messaging.notes['session-a12'] = savedNote(
        'session-a12', 'Previously saved notes.',
        followUpPlan: 'Previously agreed private follow-up.');
    await openNotes(tester, messaging,
        booking: testSession(status: 'cancelled'));

    expect(currentDraft(tester), 'Previously saved notes.');
    expect(followUpDraft(tester), 'Previously agreed private follow-up.');
    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: find.byKey(const ValueKey('note-follow-up')),
                matching: find.byType(EditableText)))
            .readOnly,
        isTrue);
    expect(
        tester
            .widget<EditableText>(find.descendant(
                of: find.byKey(const ValueKey('note-summary')),
                matching: find.byType(EditableText)))
            .readOnly,
        isTrue);
    expect(find.text('This session is cancelled. Saved notes are read-only.'),
        findsOneWidget);
    expect(find.text('Save note'), findsNothing);
    expect(messaging.savedNoteIds, isEmpty);
  });

  testWidgets(
      'keeps a failed draft on bottom-tab navigation until discard is confirmed',
      (tester) async {
    final messaging = TestMindCareMessaging()
      ..noteSaveError = StateError('Unavailable');
    await openNotesInApp(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'A failed draft to keep.');
    await save(tester);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this session note?'), findsOneWidget);
    expect(find.text('Hello, Test Counsellor'), findsNothing);
    await tester.tap(find.text('Stay on note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'A failed draft to keep.');

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard draft and leave'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Test Counsellor'), findsOneWidget);
    expect(find.byType(SessionNotesScreen), findsNothing);
    expect(messaging.savedNoteIds, ['session-a12']);
  });

  testWidgets(
      'protects a pending note save and releases navigation after confirmation',
      (tester) async {
    final completion = Completer<void>();
    final messaging = TestMindCareMessaging()
      ..pendingNoteSave = completion.future;
    await openNotesInApp(tester, messaging);
    await tester.enterText(find.byKey(const ValueKey('note-summary')),
        'A note still being saved.');
    await save(tester);

    await tester.ensureVisible(find.text('View calendar'));
    await tester.tap(find.text('View calendar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A save already in progress may still finish.'),
        findsOneWidget);
    await tester.tap(find.text('Stay on note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'A note still being saved.');

    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Note saved.'), findsOneWidget);
    await tester.ensureVisible(find.text('View calendar'));
    await tester.tap(find.text('View calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Session calendar'), findsOneWidget);
    expect(find.text('Leave this session note?'), findsNothing);
  });

  testWidgets(
      'requires a discard choice before opening the conversation from a dirty note',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await openNotesInApp(tester, messaging);
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'Private unfinished note.');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Open conversation'));
    await tester.tap(find.text('Open conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this session note?'), findsOneWidget);
    await tester.tap(find.text('Stay on note'));
    await tester.pumpAndSettle();
    expect(currentDraft(tester), 'Private unfinished note.');

    await tester.ensureVisible(find.text('Open conversation'));
    await tester.tap(find.text('Open conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard draft and leave'));
    await tester.pumpAndSettle();
    expect(find.text('Assigned support conversation'), findsOneWidget);
    expect(find.byType(SessionNotesScreen), findsNothing);
  });

  testWidgets('rejects an empty note and caps the summary at 10000 characters',
      (tester) async {
    final messaging = TestMindCareMessaging();
    await openNotes(tester, messaging);
    await tester.enterText(find.byKey(const ValueKey('note-summary')), '   ');
    await save(tester);
    expect(find.text('Enter a note between 1 and 10000 characters.'),
        findsOneWidget);
    expect(messaging.savedNoteIds, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('note-summary')),
        List.filled(10001, 'a').join());
    expect(currentDraft(tester).length, 10000);
    await save(tester);
    expect(messaging.savedSummaries.single.length, 10000);
  });

  testWidgets(
      'keeps the editor and save action reachable with large text and a keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final messaging = TestMindCareMessaging();
    addTearDown(messaging.close);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!,
      ),
      home: Scaffold(
          body: SessionNotesScreen(
        booking: testSession(status: 'scheduled'),
        profile: counsellorProfile(),
        messaging: messaging,
        onViewCalendar: () {},
      )),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('note-summary')));
    await tester.enterText(
        find.byKey(const ValueKey('note-summary')), 'A short session summary.');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('note-follow-up')));
    await tester.enterText(find.byKey(const ValueKey('note-follow-up')),
        'A short private follow-up plan.');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save note'));
    await tester.pumpAndSettle();
    expect(find.text('Save note').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();
    expect(messaging.savedFollowUpPlans, ['A short private follow-up plan.']);
    expect(tester.takeException(), isNull);
  });
}
