import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ExternalDisplay {
  ExternalDisplay._();
  static final instance = ExternalDisplay._();

  static const _channel = MethodChannel('orbit/display');
  final connected = ValueNotifier(false);
  (int, int, int, bool)? _shown;

  bool enabled = true;

  Future<void> init() async {
    if (defaultTargetPlatform != TargetPlatform.iOS || !enabled) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'connected') connected.value = call.arguments == true;
    });
    try {
      connected.value =
          await _channel.invokeMethod<bool>('isConnected') ?? false;
    } on MissingPluginException catch (_) {
    }
  }

  void show(int address, int width, int height, {bool fill = true}) {
    if (!connected.value || address == 0) return;
    final key = (address, width, height, fill);
    if (_shown == key) return;
    _shown = key;
    _channel.invokeMethod('show', {
      'address': address,
      'width': width,
      'height': height,
      'rowBytes': width * 4,
      'fill': fill,
    });
  }

  void setActive(bool active) {
    if (defaultTargetPlatform != TargetPlatform.iOS || !enabled) return;
    _channel.invokeMethod('setActive', active).catchError((_) => null);
  }

  void hide() {
    if (_shown == null) return;
    _shown = null;
    _channel.invokeMethod('hide');
  }
}
