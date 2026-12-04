import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_counsellor/app/app.dart';

void main() {
  testWidgets('shows the counsellor scaffold screen', (tester) async {
    await tester.pumpWidget(const MindCareCounsellorApp());

    expect(find.text('Counsellor application scaffold'), findsOneWidget);
  });
}
