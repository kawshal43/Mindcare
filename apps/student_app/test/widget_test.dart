import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_student/main.dart';

void main() {
  testWidgets('shows the starter screen', (tester) async {
    await tester.pumpWidget(const MindCareApp());

    expect(find.text('University mental health support'), findsOneWidget);
  });
}
