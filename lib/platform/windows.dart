import 'package:flutter/services.dart';

import '../core/retro_core.dart';
import '../models/models.dart';

class OrbitWindows {
  OrbitWindows._();
  static final instance = OrbitWindows._();
  static const _channel = MethodChannel('orbit/window');

  bool supported = false;

  String? initialGameId;

  Future<void> init() async {
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('info');
      supported = info?['supported'] == true;
      initialGameId = info?['gameId'] as String?;
    } on MissingPluginException {
      supported = false;
    } on PlatformException {
      supported = false;
    }
  }

  bool get isGameWindow => initialGameId != null;

  Future<void> open(Game game) =>
      _channel.invokeMethod('open', {'gameId': game.id, 'title': game.name});

  Future<void> close() => _channel.invokeMethod('close');

  static String coreKey(GameSystem system) =>
      retroCoreFor(system)?.name ?? system.name;

  Future<bool> claim(GameSystem system) async {
    if (!supported) return true;
    try {
      return await _channel.invokeMethod<bool>('claim', coreKey(system)) ??
          true;
    } on PlatformException {
      return true;
    }
  }

  Future<void> release(GameSystem system) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod('release', coreKey(system));
    } on PlatformException catch (_) {
    }
  }
}
