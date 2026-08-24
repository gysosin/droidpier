import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_android_dex/ui/shell/app_shell.dart';
import 'package:open_android_dex/ui/theme/dex_theme.dart';

/// Desktop keyboard behaviour.
///
/// A desktop environment is expected to open its launcher from the keyboard and
/// close whatever is open with Escape. Asserting it here rather than trusting
/// that the intent is wired.
void main() {
  Future<void> pumpShell(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final MockOpenDexFacade facade = MockOpenDexFacade(
      scenario: MockScenario.ready,
    );
    addTearDown(facade.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        home: AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 24, 22),
        ),
      ),
    );
    await tester.pump();
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  testWidgets('Ctrl+Space opens and closes the launcher', (
    WidgetTester tester,
  ) async {
    await pumpShell(tester);
    expect(find.text('Search apps…'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.text('Search apps…'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('Search apps…'), findsNothing);
  });

  testWidgets('the desk clock ticks on its own', (WidgetTester tester) async {
    // No `now`, so the shell runs its own clock — the product path.
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final MockOpenDexFacade facade = MockOpenDexFacade(
      scenario: MockScenario.ready,
    );
    addTearDown(facade.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        home: AppShell(snapshot: facade.snapshot, facade: facade),
      ),
    );
    await tester.pump();
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // The real assertion: the desk shows the wall clock, not the time some
    // snapshot happened to arrive. Nothing else in this test moves it.
    String expected() {
      final DateTime n = DateTime.now();
      final int h = n.hour % 12 == 0 ? 12 : n.hour % 12;
      return '$h:${n.minute.toString().padLeft(2, '0')}';
    }

    expect(find.text(expected()), findsWidgets);

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    // Still correct after the timer fires — and reaching teardown without a
    // "Timer is still pending" failure proves the ticker is cancelled.
    expect(find.text(expected()), findsWidgets);
  });

  testWidgets('Escape closes the launcher', (WidgetTester tester) async {
    await pumpShell(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.text('Search apps…'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(
      find.text('Search apps…'),
      findsNothing,
      reason: 'a surface you cannot leave is a trap',
    );
  });
}
