import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_counsellor/main.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'test_auth.dart';

void main() {
  testWidgets('waits for initialization before showing sign in',
      (tester) async {
    final connection = Completer<MindCareAuth>();
    final auth = TestMindCareAuth();
    addTearDown(auth.close);
    await tester
        .pumpWidget(CounsellorStartup(connect: () => connection.future));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);

    connection.complete(auth);
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('shows a safe startup failure and reconnects on retry',
      (tester) async {
    int attempts = 0;
    final reconnect = Completer<MindCareAuth>();
    final auth = TestMindCareAuth();
    addTearDown(auth.close);
    Future<MindCareAuth> connect() async {
      attempts++;
      if (attempts == 1) {
        throw StateError('Internal configuration details');
      }
      return reconnect.future;
    }

    await tester.pumpWidget(CounsellorStartup(connect: connect));
    await tester.pumpAndSettle();

    expect(find.text('MindCare could not start. Please try again.'),
        findsOneWidget);
    expect(find.textContaining('Internal configuration'), findsNothing);
    expect(attempts, 1);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Retry'), findsNothing);

    reconnect.complete(auth);
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
