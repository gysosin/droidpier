import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/ui/workspace/window_input.dart';

/// The seam that defers M8's open question: does the backend want raw pointer
/// events from the UI, or does the embedded surface consume them itself?
///
/// Both strategies are exercised so whichever answer comes back is already
/// covered, rather than the wrong one being discovered late.
void main() {
  group('pointer mapping', _mappingTests);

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

/// The pointer mapping is separated out because a wrong phase or a wrong
/// coordinate space puts every touch in the wrong place on the phone, and no
/// widget test would catch that by eye.
void _mappingTests() {
  test('each pointer phase maps to the backend phase', () {
    const Offset at = Offset(120, 340);
    WindowPointerSample? map(PointerEvent e) => windowPointerSample(e, at);

    expect(map(const PointerDownEvent())?.phase, WindowPointerPhase.down);
    expect(map(const PointerMoveEvent())?.phase, WindowPointerPhase.move);
    expect(map(const PointerUpEvent())?.phase, WindowPointerPhase.up);
    expect(map(const PointerCancelEvent())?.phase, WindowPointerPhase.cancel);
    expect(map(const PointerScrollEvent())?.phase, WindowPointerPhase.scroll);
  });

  test('a hover is dropped rather than guessed at', () {
    expect(
      windowPointerSample(const PointerHoverEvent(), Offset.zero),
      isNull,
      reason: 'the backend has no phase for hover',
    );
  });

  test('the sample carries surface coordinates, not widget ones', () {
    final WindowPointerSample? s = windowPointerSample(
      const PointerDownEvent(position: Offset(10, 10), pointer: 7),
      const Offset(540, 960),
    );
    expect(s!.x, 540);
    expect(s.y, 960);
    expect(s.pointerId, 7);
  });

  test('scroll deltas survive the conversion', () {
    final WindowPointerSample? s = windowPointerSample(
      const PointerScrollEvent(scrollDelta: Offset(0, -53)),
      Offset.zero,
    );
    expect(s!.scrollDeltaY, -53);
  });
}
