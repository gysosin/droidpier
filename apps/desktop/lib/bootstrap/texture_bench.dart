import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_dex_texture/open_dex_texture.dart';

const _width = 1280;
const _height = 720;
const _sampleDuration = Duration(seconds: 10);
const _hardTimeout = Duration(seconds: 30);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _TextureBench());
}

class _TextureBench extends StatefulWidget {
  const _TextureBench();

  @override
  State<_TextureBench> createState() => _TextureBenchState();
}

class _TextureBenchState extends State<_TextureBench> {
  static const _texture = OpenDexTexture();

  int? _textureId;
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    _watchdog = Timer(_hardTimeout, () {
      stderr.writeln('texture_bench failed: hard timeout exceeded');
      exit(2);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  Future<void> _run() async {
    Directory? temporaryDirectory;
    Process? ffmpeg;
    var resultCode = 1;
    try {
      temporaryDirectory = await Directory.systemTemp.createTemp(
        'open-dex-texture-bench-',
      );
      final fifoPath = '${temporaryDirectory.path}/frames.rgba';
      final mkfifo = await Process.run('mkfifo', [fifoPath]);
      if (mkfifo.exitCode != 0) {
        throw StateError('mkfifo failed: ${mkfifo.stderr}');
      }

      final textureId = await _texture.create(
        fifoPath: fifoPath,
        width: _width,
        height: _height,
      );
      if (!mounted) return;
      setState(() => _textureId = textureId);
      await WidgetsBinding.instance.endOfFrame;

      final clockTicksPerSecond = await _clockTicksPerSecond();
      final cpuBefore = await _processCpuTicks();
      final elapsed = Stopwatch()..start();
      ffmpeg = await Process.start('ffmpeg', [
        '-hide_banner',
        '-loglevel',
        'error',
        '-nostdin',
        '-y',
        '-re',
        '-f',
        'lavfi',
        '-i',
        'testsrc2=size=${_width}x$_height:rate=60',
        '-t',
        '${_sampleDuration.inSeconds}',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        fifoPath,
      ]);
      ffmpeg.stdout.drain<void>();
      final errorOutput = ffmpeg.stderr
          .transform(systemEncoding.decoder)
          .join();

      await Future<void>.delayed(_sampleDuration);
      final stats = await _texture.stats(textureId);
      final cpuAfter = await _processCpuTicks();
      elapsed.stop();

      final seconds =
          elapsed.elapsedMicroseconds / Duration.microsecondsPerSecond;
      final fps = stats.frames / _sampleDuration.inSeconds;
      final cpuPercent =
          (cpuAfter - cpuBefore) / clockTicksPerSecond / seconds * 100;
      stdout.writeln(
        'texture_bench fps=${fps.toStringAsFixed(1)} '
        'dropped=${stats.droppedFrames} '
        'cpu_pct=${cpuPercent.toStringAsFixed(1)}',
      );
      resultCode = fps >= 58 ? 0 : 1;

      ffmpeg.kill(ProcessSignal.sigterm);
      await ffmpeg.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          ffmpeg?.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
      final ffmpegError = await errorOutput;
      if (stats.frames == 0 && ffmpegError.trim().isNotEmpty) {
        stderr.writeln(ffmpegError.trim());
      }
      ffmpeg = null;
      await _texture.close(textureId);
      _textureId = null;
    } on Object catch (error, stackTrace) {
      stderr.writeln('texture_bench failed: $error');
      stderr.writeln(stackTrace);
    } finally {
      ffmpeg?.kill(ProcessSignal.sigkill);
      if (_textureId case final textureId?) {
        await _texture.close(textureId);
      }
      if (temporaryDirectory != null) {
        await temporaryDirectory.delete(recursive: true);
      }
      _watchdog?.cancel();
      exit(resultCode);
    }
  }

  Future<int> _clockTicksPerSecond() async {
    final result = await Process.run('getconf', ['CLK_TCK']);
    final ticks = int.tryParse(result.stdout.toString().trim());
    if (result.exitCode != 0 || ticks == null || ticks < 1) {
      throw StateError('Could not read CLK_TCK from getconf.');
    }
    return ticks;
  }

  Future<int> _processCpuTicks() async {
    final stat = await File('/proc/$pid/stat').readAsString();
    final commandEnd = stat.lastIndexOf(')');
    if (commandEnd < 0) throw const FormatException('Invalid /proc stat line.');
    final fields = stat.substring(commandEnd + 2).trim().split(' ');
    return int.parse(fields[11]) + int.parse(fields[12]);
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(
        color: Colors.black,
        child: switch (_textureId) {
          final textureId? => Texture(
            textureId: textureId,
            filterQuality: FilterQuality.low,
          ),
          null => const SizedBox.expand(),
        },
      ),
    );
  }
}
