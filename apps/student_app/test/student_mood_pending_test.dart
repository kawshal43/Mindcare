import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';
import 'package:mindcare_student/features/mood/student_mood_screen.dart';

void main() {
  testWidgets('the mood picker stays fixed until its pending save finishes',
      (tester) async {
    final wellbeing = _PendingMood();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StudentMoodScreen(wellbeing: wellbeing, uid: 'student-a'))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A pending reflection');
    await tester.pumpAndSettle();
    if (find.text("Save today's mood").evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.text("Save today's mood"), 200,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.text("Save today's mood"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Save today's mood"));
    await tester.pumpAndSettle();
    expect(wellbeing.savedMood, 3);
    expect(find.text('Selected · Good'), findsOneWidget);

    final picker =
        find.ancestor(of: find.text('Great'), matching: find.byType(InkWell));
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    expect(tester.widget<InkWell>(picker).onTap, isNull);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(find.text('Selected · Good'), findsOneWidget);
    expect(wellbeing.saves, 1);

    wellbeing.wait.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Great'));
    await tester.pumpAndSettle();
    expect(find.text('Selected · Great'), findsOneWidget);
  });
}

class _PendingMood extends Fake implements StudentWellbeing {
  final wait = Completer<void>();
  int? savedMood;
  int saves = 0;

  @override
  Future<void> saveMood(int mood, String reflection) async {
    saves++;
    savedMood = mood;
    await wait.future;
  }
}
