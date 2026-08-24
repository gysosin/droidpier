import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/bootstrap/reporting_facade.dart';
import 'package:open_android_dex/main.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

void main() {
  testWidgets('bootstrap injects the facade into Claude UI', (tester) async {
    final facade = MockOpenDexFacade(scenario: MockScenario.disconnected);

    await tester.pumpWidget(OpenDexApplication(facade: facade));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('OPEN ANDROID DEX'), findsOneWidget);
    expect(find.text('Connect phone'), findsOneWidget);
  });

  test('reporting facade publishes typed command failures', () async {
    final errors = <OpenDexError>[];
    final facade = ReportingOpenDexFacade(
      delegate: MockOpenDexFacade(scenario: MockScenario.ready),
      onError: errors.add,
    );
    addTearDown(facade.dispose);

    final result = await facade.focusWindow('missing-window');

    expect(result, isA<CommandFailure<void>>());
    expect(errors, hasLength(1));
    expect(errors.single.message, 'That application window has closed.');
  });
}
