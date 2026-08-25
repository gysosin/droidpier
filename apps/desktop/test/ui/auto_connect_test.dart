import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/ui/shell/app_shell.dart';
import 'package:open_android_dex/ui/theme/dex_theme.dart';
import 'package:open_dex_api/open_dex_api.dart';

/// Connecting on its own is only correct when there is no question to answer.
/// One authorised phone is not a choice; none, several, or an unauthorised one
/// each are, and guessing at those is how a product connects to the wrong
/// device.
void main() {
  Future<List<String>> pump(
    WidgetTester tester,
    List<DeviceSummary> devices, {
    LoadStatus deviceStatus = LoadStatus.ready,
    BootPhase boot = BootPhase.idle,
  }) async {
    final List<String> calls = <String>[];
    final _RecordingFacade facade = _RecordingFacade(
      calls: calls,
      snapshot: OpenDexSnapshot(
        deviceStatus: deviceStatus,
        devices: devices,
        boot: BootState(phase: boot),
      ),
    );
    addTearDown(facade.dispose);
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        // A fixed `now` stops the shell starting its own clock ticker, which
        // would otherwise still be pending when the tree is torn down.
        home: AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 25, 10),
        ),
      ),
    );
    await tester.pump();
    // Long enough for the staggered entrances to fire; a Timer still pending
    // at teardown fails the test regardless of the assertion.
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    return calls;
  }

  DeviceSummary device(String id, DeviceStatus status) => DeviceSummary(
    id: id,
    name: 'Phone $id',
    connectionKind: DeviceConnectionKind.usb,
    status: status,
  );

  testWidgets('one authorised phone connects without being asked', (
    WidgetTester tester,
  ) async {
    final List<String> calls = await pump(tester, <DeviceSummary>[
      device('a', DeviceStatus.authorized),
    ]);
    expect(calls, <String>['select:a', 'connect']);
  });

  testWidgets('two phones wait for a choice', (WidgetTester tester) async {
    final List<String> calls = await pump(tester, <DeviceSummary>[
      device('a', DeviceStatus.authorized),
      device('b', DeviceStatus.authorized),
    ]);
    expect(calls, isEmpty, reason: 'only the person knows which one they mean');
  });

  testWidgets('an unauthorised phone is never connected to', (
    WidgetTester tester,
  ) async {
    final List<String> calls = await pump(tester, <DeviceSummary>[
      device('a', DeviceStatus.unauthorized),
    ]);
    expect(calls, isEmpty);
  });

  testWidgets('no phones, nothing attempted', (WidgetTester tester) async {
    final List<String> calls = await pump(
      tester,
      const <DeviceSummary>[],
      deviceStatus: LoadStatus.empty,
    );
    expect(calls, isEmpty);
  });

  testWidgets('a failed attempt is retried rather than stranding the desk', (
    WidgetTester tester,
  ) async {
    // The first cut latched before calling, so one transient failure — an adb
    // server still starting, a device that flickered during discovery — left
    // the app on the boot screen forever with no retry. That is what was
    // observed at runtime, and it is what this covers.
    final List<String> calls = <String>[];
    final _RecordingFacade facade = _RecordingFacade(
      calls: calls,
      failConnectTimes: 1,
      snapshot: OpenDexSnapshot(
        deviceStatus: LoadStatus.ready,
        devices: <DeviceSummary>[device('a', DeviceStatus.authorized)],
      ),
    );
    addTearDown(facade.dispose);
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        home: AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 25, 10),
        ),
      ),
    );
    // Long enough for the one-second backoff to elapse twice.
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    // Exactly two: the first failed, the second succeeded, and success stops
    // it. A third would mean success was not being latched.
    expect(
      calls.where((String c) => c == 'connect').length,
      2,
      reason: 'the failure must not be the end of it, and success must end it',
    );
  });

  testWidgets('a failed select spends an attempt but still retries', (
    WidgetTester tester,
  ) async {
    // The early-return path: `selectDevice` failing used to schedule nothing,
    // so the attempt was spent with no follow-up.
    final List<String> calls = <String>[];
    final _RecordingFacade facade = _RecordingFacade(
      calls: calls,
      failSelectTimes: 1,
      snapshot: OpenDexSnapshot(
        deviceStatus: LoadStatus.ready,
        devices: <DeviceSummary>[device('a', DeviceStatus.authorized)],
      ),
    );
    addTearDown(facade.dispose);
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        home: AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 25, 10),
        ),
      ),
    );
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(
      calls.where((String c) => c == 'connect').length,
      1,
      reason: 'the second attempt selected successfully and then connected',
    );
  });

  testWidgets('it gives up rather than retrying forever', (
    WidgetTester tester,
  ) async {
    final List<String> calls = <String>[];
    final _RecordingFacade facade = _RecordingFacade(
      calls: calls,
      failConnectTimes: 99,
      snapshot: OpenDexSnapshot(
        deviceStatus: LoadStatus.ready,
        devices: <DeviceSummary>[device('a', DeviceStatus.authorized)],
      ),
    );
    addTearDown(facade.dispose);
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: DexTheme.dark(),
        home: AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 25, 10),
        ),
      ),
    );
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(
      calls.where((String c) => c == 'connect').length,
      lessThanOrEqualTo(3),
      reason: 'a phone that cannot connect must not be hammered',
    );
  });

  testWidgets('an already-connected session is left alone', (
    WidgetTester tester,
  ) async {
    final List<String> calls = await pump(tester, <DeviceSummary>[
      device('a', DeviceStatus.authorized),
    ], boot: BootPhase.ready);
    expect(
      calls,
      isEmpty,
      reason: 'reconnecting over a live session would tear it down',
    );
  });
}

/// Records the two commands under test and does nothing else.
class _RecordingFacade implements OpenDexFacade {
  _RecordingFacade({
    required this.calls,
    required OpenDexSnapshot snapshot,
    this.failConnectTimes = 0,
    this.failSelectTimes = 0,
  }) : _snapshot = snapshot;

  final List<String> calls;

  /// How many `connectSelectedDevice` calls fail before one succeeds.
  final int failConnectTimes;
  int _connectCalls = 0;

  /// How many `selectDevice` calls fail before one succeeds.
  final int failSelectTimes;
  int _selectCalls = 0;
  final OpenDexSnapshot _snapshot;
  final StreamController<OpenDexSnapshot> _controller =
      StreamController<OpenDexSnapshot>.broadcast();

  @override
  OpenDexSnapshot get snapshot => _snapshot;

  @override
  Stream<OpenDexSnapshot> get states => _controller.stream;

  @override
  Future<VoidResult> selectDevice(String deviceId) async {
    calls.add('select:$deviceId');
    _selectCalls++;
    if (_selectCalls <= failSelectTimes) {
      return const CommandFailure(
        OpenDexError(code: OpenDexErrorCode.deviceOffline, message: 'not yet'),
      );
    }
    return const CommandSuccess(null);
  }

  @override
  Future<VoidResult> connectSelectedDevice() async {
    calls.add('connect');
    _connectCalls++;
    if (_connectCalls <= failConnectTimes) {
      return const CommandFailure(
        OpenDexError(
          code: OpenDexErrorCode.connectionFailed,
          message: 'not yet',
        ),
      );
    }
    return const CommandSuccess(null);
  }

  @override
  Future<void> dispose() async => _controller.close();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not under test');
}
