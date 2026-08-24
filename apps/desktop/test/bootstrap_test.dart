import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/main.dart';
import 'package:open_dex_core/open_dex_core.dart';

void main() {
  testWidgets('bootstrap injects the facade into Claude UI', (tester) async {
    final facade = MockOpenDexFacade(scenario: MockScenario.disconnected);

    await tester.pumpWidget(OpenDexApplication(facade: facade));

    expect(find.text('Open Android DEX'), findsOneWidget);
    expect(find.text('Connect phone'), findsOneWidget);
  });
}
