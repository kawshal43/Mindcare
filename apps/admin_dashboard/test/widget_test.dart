import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/main.dart';

void main() {
  testWidgets('shows the admin scaffold screen', (tester) async {
    await tester.pumpWidget(const MindCareAdminApp());

    expect(find.text('Admin dashboard scaffold'), findsOneWidget);
  });
}
