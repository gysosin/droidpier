import 'package:flutter_test/flutter_test.dart';
import 'package:open_android_dex/main.dart';
import 'package:open_dex_core/open_dex_core.dart';

void main() {
  testWidgets('bootstrap injects the facade contract', (tester) async {
    final facade = MockOpenDexFacade();
    addTearDown(facade.dispose);

    await tester.pumpWidget(BackendBootstrapPlaceholder(facade: facade));

    expect(find.text('Backend ready: Connected'), findsOneWidget);
  });
}
