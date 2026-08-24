import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/ui/workspace/window_input.dart';

/// The seam that defers M8's open question: does the backend want raw pointer
/// events from the UI, or does the embedded surface consume them itself?
///
/// Both strategies are exercised so whichever answer comes back is already
/// covered, rather than the wrong one being discovered late.
void main() {
  testWidgets('the surface strategy passes the child straight through', (
    WidgetTester tester,
  ) async {
    const WindowInput input = SurfaceConsumesInput();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: input.wrap(enabled: true, child: const Text('surface')),
        ),
      ),
    );
    expect(find.text('surface'), findsOneWidget);
  });

  testWidgets('forwarding reports positions in surface pixels', (
    WidgetTester tester,
  ) async {
    final List<Offset> seen = <Offset>[];
    // A 1080-wide phone surface shown in a 270-wide frame: a tap at the centre
    // of the frame is a tap at 540 on the phone, not 135. Getting this wrong
    // would put every touch in the wrong place.
    final WindowInput input = ForwardInputToBackend(
      surfacePixelSize: const Size(1080, 1920),
      onPointer: (PointerEvent _, Offset surface) => seen.add(surface),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 270,
              height: 480,
              child: input.wrap(
                enabled: true,
                child: const ColoredBox(
                  key: Key('surface'),
                  color: Color(0xFF000000),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tapAt(tester.getCenter(find.byKey(const Key('surface'))));
    await tester.pump();

    expect(seen, isNotEmpty);
    expect(seen.first.dx, closeTo(540, 1));
    expect(seen.first.dy, closeTo(960, 1));
  });

  testWidgets('an unfocused window forwards nothing', (
    WidgetTester tester,
  ) async {
    final List<Offset> seen = <Offset>[];
    final WindowInput input = ForwardInputToBackend(
      surfacePixelSize: const Size(1080, 1920),
      onPointer: (PointerEvent _, Offset surface) => seen.add(surface),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 270,
            height: 480,
            child: input.wrap(
              enabled: false,
              child: const ColoredBox(
                key: Key('surface'),
                color: Color(0xFF000000),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('surface'))));
    await tester.pump();

    expect(seen, isEmpty, reason: 'input belongs to the focused window only');
  });
}
