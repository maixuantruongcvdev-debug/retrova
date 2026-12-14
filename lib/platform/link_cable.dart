import 'dart:math';

import 'package:flutter/services.dart';

import '../core/emulator_core.dart';

class LinkCable {
  LinkCable._();
  static final instance = LinkCable._();
  static const _channel = MethodChannel('orbit/link');

  String? code;

  static Uri linkFor(String code) =>
      Uri(scheme: 'retrova', host: 'link', path: '/$code');

  Future<String?> host(EmulatorCore core) async {
    await close(core);
    final port = core.linkHost();
    if (port <= 0) return null;
    final c = (1000 + Random.secure().nextInt(9000)).toString();
    try {
      await _channel.invokeMethod('advertise', {'code': c, 'port': port});
    } on MissingPluginException catch (_) {
    }
    return code = c;
  }

  Future<bool> join(EmulatorCore core, String roomCode) async {
    await close(core);
    final found = await _channel.invokeMapMethod<String, Object?>('find', {
      'code': roomCode.trim(),
    });
    final host = found?['host'] as String?;
    final port = found?['port'] as int?;
    if (host == null || port == null) return false;
    return core.linkJoin(host, port);
  }

  Future<void> close(EmulatorCore core) async {
    code = null;
    core.linkClose();
    try {
      await _channel.invokeMethod('stop');
    } on MissingPluginException catch (_) {
    }
  }
}
