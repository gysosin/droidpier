import 'dart:io';

import 'package:open_dex_platform/open_dex_platform.dart';
import 'package:test/test.dart';

void main() {
  test('system executor writes input through a closed stdin pipe', () async {
    if (!Platform.isLinux && !Platform.isMacOS) return;

    final output = await const SystemProcessExecutor().run('/bin/sh', const [
      '-c',
      r'read value; printf "%s" "$value"',
    ], input: '654321\n');

    expect(output.succeeded, isTrue);
    expect(output.stdout, '654321');
  });
}
