import 'package:flutter/services.dart';

const _channel = MethodChannel('orbit/photos');

Future<bool> savePhoto(String path, {String? album}) async {
  try {
    return await _channel.invokeMethod<bool>('save', {
          'path': path,
          'album': album,
        }) ??
        false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
