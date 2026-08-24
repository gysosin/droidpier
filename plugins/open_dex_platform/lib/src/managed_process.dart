import 'dart:async';
import 'dart:io';

abstract interface class ManagedProcess {
  Future<int> get exitCode;

  bool kill();
}

abstract interface class ManagedProcessLauncher {
  Future<ManagedProcess> start(
    String executable,
    List<String> arguments, {
    Map<String, String> environment,
    String? workingDirectory,
  });
}

class SystemManagedProcessLauncher implements ManagedProcessLauncher {
  const SystemManagedProcessLauncher();

  @override
  Future<ManagedProcess> start(
    String executable,
    List<String> arguments, {
    Map<String, String> environment = const {},
    String? workingDirectory,
  }) async {
    final process = await Process.start(
      executable,
      arguments,
      mode: ProcessStartMode.normal,
      runInShell: false,
      environment: environment.isEmpty ? null : environment,
      workingDirectory: workingDirectory,
    );
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    return SystemManagedProcess(process);
  }
}

class SystemManagedProcess implements ManagedProcess {
  SystemManagedProcess(this._process);

  final Process _process;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  bool kill() => _process.kill();
}
