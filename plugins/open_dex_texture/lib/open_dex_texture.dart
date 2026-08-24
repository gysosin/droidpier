import 'package:flutter/services.dart';

/// Owns native Flutter textures backed by raw RGBA frame FIFOs.
class OpenDexTexture {
  const OpenDexTexture();

  static const MethodChannel _channel = MethodChannel('open_dex_texture');

  Future<int> create({
    required String fifoPath,
    required int width,
    required int height,
  }) async {
    final textureId = await _channel.invokeMethod<int>('create', {
      'fifoPath': fifoPath,
      'width': width,
      'height': height,
    });
    if (textureId == null) {
      throw PlatformException(
        code: 'texture-create-failed',
        message: 'The Linux texture registrar returned no texture id.',
      );
    }
    return textureId;
  }

  Future<void> close(int textureId) =>
      _channel.invokeMethod<void>('close', {'textureId': textureId});

  Future<int> frameCount(int textureId) async =>
      await _channel.invokeMethod<int>('frameCount', {
        'textureId': textureId,
      }) ??
      0;
}
