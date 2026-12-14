import 'dart:ui' show PlatformDispatcher, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum HingeStatus { unknown, closed, partiallyOpen, fullyOpen }

class Hinge {
  Hinge._();
  static final instance = Hinge._();
  static const _channel = MethodChannel('orbit/hinge');

  final status = ValueNotifier(HingeStatus.unknown);

  double angle = 0;

  final fold = ValueNotifier<Rect?>(null);

  Future<void> refresh() async {
    if (_fake >= 0 && kDebugMode) return;
    try {
      final now = await _channel.invokeMapMethod<String, Object?>('get');
      if (now != null) _set(now);
    } on MissingPluginException catch (_) {
    }
  }

  bool get unfolded =>
      status.value == HingeStatus.partiallyOpen ||
      status.value == HingeStatus.fullyOpen;

  static const _fake = int.fromEnvironment('ORBIT_HINGE', defaultValue: -1);

  static const _fakeFold = String.fromEnvironment('ORBIT_FOLD');

  Future<void> init() async {
    if (kDebugMode && _fake >= 0) {
      status.value = HingeStatus.values[_fake.clamp(0, 3)];
      if (_fakeFold == 'v') {
        final v = PlatformDispatcher.instance.views.first;
        final size = v.physicalSize / v.devicePixelRatio;
        fold.value = Rect.fromLTWH(size.width / 2 - 1, 0, 2, size.height);
      }
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'update') _set(call.arguments as Map);
    });
    await refresh();
  }

  void _set(Map<dynamic, dynamic> m) {
    final i = (m['status'] as int?) ?? 0;
    angle = (m['angle'] as num?)?.toDouble() ?? 0;
    status.value = HingeStatus.values[i.clamp(0, 3)];
    final f = m['fold'];
    fold.value = f is List && f.length == 4
        ? Rect.fromLTWH(
            (f[0] as num).toDouble(),
            (f[1] as num).toDouble(),
            (f[2] as num).toDouble(),
            (f[3] as num).toDouble(),
          )
        : null;
  }
}
