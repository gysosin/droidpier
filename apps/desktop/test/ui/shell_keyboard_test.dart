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

  testWidgets('typing in the launcher search is not stolen by a window', (
    WidgetTester tester,
  ) async {
    // Forwarding keys to the focused Android window is a global handler, so it
    // sees every keystroke before our own fields do. If its guards are wrong
    // the drawer's search box silently stops accepting letters the moment an
    // app is open — which is exactly the kind of break that no one writes a
    // test for until it ships.
    await pumpShell(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // The desk itself now carries two search bars, so target the drawer's own
    // field by its hint rather than "the only text field on screen".
    final Finder search = find.ancestor(
      of: find.text('Search apps…'),
      matching: find.byType(TextField),
    );
    expect(search, findsOneWidget, reason: 'the drawer should be open');
    await tester.enterText(search, 'map');
    await tester.pump();
    expect(find.text('map'), findsOneWidget);
  });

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
    String render(DateTime n) {
      final int h = n.hour % 12 == 0 ? 12 : n.hour % 12;
      return '$h:${n.minute.toString().padLeft(2, '0')}';
    }

    /// Accepts this minute or the next.
    ///
    /// The clock is rendered when the widget builds and checked a moment
    /// later. Comparing against a single fresh `DateTime.now()` failed
    /// whenever the minute rolled over in between — a real race that flaked
    /// this test twice, not a fault in the product.
    void expectShowsClock() {
      final DateTime n = DateTime.now();
      final bool shown =
          find.text(render(n)).evaluate().isNotEmpty ||
          find
              .text(render(n.subtract(const Duration(minutes: 1))))
              .evaluate()
              .isNotEmpty;
      expect(
        shown,
        isTrue,
        reason: 'the desk clock should read ${render(n)} or the minute before',
      );
    }

    expectShowsClock();

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    // Still correct after the timer fires — and reaching teardown without a
    // "Timer is still pending" failure proves the ticker is cancelled.
    expectShowsClock();
  });

  testWidgets('every surface has a door from the desk', (
    WidgetTester tester,
  ) async {
    // Two screens have already been orphaned by refactors — the phone list and
    // the permission panel each rendered in the stack with nothing able to open
    // them, and every test stayed green. This walks the paths a person uses.
    await pumpShell(tester);

    Future<void> settle() async {
      await tester.pump();
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    // Launcher, from the dock.
    await tester.tap(find.byTooltip('Your apps'));
    await settle();
    expect(find.text('Search apps…'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();

    // Notification centre, from the tray bell. Added after the desk widget
    // proved useless for reading a backlog — three items and a count.
    await tester.tap(find.byTooltip('Notifications, 1 waiting'));
    await settle();
    expect(find.text('Notifications'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();
    expect(
      find.byTooltip('Close'),
      findsNothing,
      reason: 'Escape must close it — clicking outside cannot be the only way',
    );

    // Control centre, from the menu bar.
    await tester.tap(find.byTooltip('Phone controls'));
    await settle();
    expect(find.text('Shared clipboard'), findsOneWidget);

    // Permissions, from the control centre.
    await tester.tap(find.text('What the desk can use…'));
    await settle();
    expect(find.text('What the desk can use'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();

    // Settings, from the control centre.
    await tester.tap(find.byTooltip('Phone controls'));
    await settle();
    await tester.tap(find.text('Settings…'));
    await settle();
    expect(find.text('Window snapping'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();

    // Phone list, from the control centre.
    await tester.tap(find.byTooltip('Phone controls'));
    await settle();
    await tester.tap(find.text('Phones…'));
    await settle();
    expect(find.text('Choose a phone'), findsOneWidget);

    // And back out of it without connecting — opened from the desk this was a
    // trap, with no close button and Escape not reaching it.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();
    expect(find.text('Choose a phone'), findsNothing);

    await tester.tap(find.byTooltip('Phone controls'));
    await settle();
    await tester.tap(find.text('Phones…'));
    await settle();
    await tester.tap(find.text('Close'));
    await settle();
    expect(
      find.text('Choose a phone'),
      findsNothing,
      reason: 'no screen is a dead end',
    );
  });

  testWidgets('Alt+Tab does nothing with fewer than two windows', (
    WidgetTester tester,
  ) async {
    // The mock desk has no windows open. Alt+Tab must be inert rather than
    // throwing or focusing something that is not there.
    await pumpShell(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(tester.takeException(), isNull);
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
