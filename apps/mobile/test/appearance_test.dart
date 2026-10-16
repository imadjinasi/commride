import 'package:commride_mobile/src/theme/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_shell_test.dart' as shell;

void main() {
  testWidgets('Profile lets the Rider pin Gelap and remembers it', (
    WidgetTester tester,
  ) async {
    final List<ThemeMode> saved = <ThemeMode>[];
    final AppearanceController appearance = AppearanceController(
      persist: (ThemeMode mode) async => saved.add(mode),
    );
    await tester.pumpWidget(
      AppearanceScope(controller: appearance, child: shell.buildShell()),
    );
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Gelap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(appearance.mode, ThemeMode.dark);
    expect(saved, <ThemeMode>[ThemeMode.dark]);
  });

  test('defaults to following the phone', () {
    expect(AppearanceController().mode, ThemeMode.system);
  });
}
