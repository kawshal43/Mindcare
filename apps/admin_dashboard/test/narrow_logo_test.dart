import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_admin/features/auth/admin_login_screen.dart';
import 'package:mindcare_admin/shared/admin_models.dart';
import 'package:mindcare_admin/shared/admin_shell.dart';
import 'package:mindcare_admin/shared/mindcare_logo.dart';

void main() {
  testWidgets(
      'the supplied logo fits in the login and navigation at 390 pixels',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> loadLogo() async {
      final logoContext = tester.element(find.byType(MindCareLogo));
      await tester.runAsync(() => precacheImage(
            const AssetImage('assets/images/mindcare_logo.png'),
            logoContext,
          ));
      await tester.pumpAndSettle();
    }

    void expectLogoToFit(Rect bounds) {
      final logo = find.descendant(
        of: find.byType(MindCareLogo),
        matching: find.byType(Image),
      );
      expect(logo, findsOneWidget);
      final asset = tester.widget<Image>(logo).image as AssetImage;
      expect(asset.assetName, 'assets/images/mindcare_logo.png');
      final rect = tester.getRect(logo);
      expect(rect.width, greaterThan(0));
      expect(rect.height, greaterThan(0));
      expect(rect.left, greaterThanOrEqualTo(bounds.left));
      expect(rect.right, lessThanOrEqualTo(bounds.right));
      expect(rect.top, greaterThanOrEqualTo(bounds.top));
      expect(rect.bottom, lessThanOrEqualTo(bounds.bottom));
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(MaterialApp(
      home: AdminLoginScreen(signIn: (_, __) async {}),
    ));
    await tester.pumpAndSettle();
    await loadLogo();
    expectLogoToFit(const Rect.fromLTWH(0, 0, 390, 844));

    await tester.pumpWidget(MaterialApp(
      home: AdminShell(
        currentSection: AdminSection.dashboard,
        breadcrumbLabel: 'Dashboard',
        adminName: 'Demo Admin',
        adminEmail: 'admin@example.test',
        onSelectSection: (_) {},
        onUpdateProfile: ({required fullName, required email}) {},
        onLogout: () {},
        body: const SizedBox.shrink(),
      ),
    ));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await loadLogo();
    expectLogoToFit(tester.getRect(find.byType(Drawer)));
  });
}
