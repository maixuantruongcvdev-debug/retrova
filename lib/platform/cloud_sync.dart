import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../data/sync.dart';
import '../data/sync_remote.dart';
import '../models/models.dart';

class CloudSync extends ChangeNotifier {
  CloudSync._();
  static final instance = CloudSync._();
  static const _channel = MethodChannel('orbit/folder');

  bool busy = false;
  String? lastError;
  SyncReport? lastReport;

  Future<bool> chooseFolder(OrbitStore store) async {
    final picked = await _channel.invokeMapMethod<String, Object?>('pick');
    if (picked == null) return false;
    store.settings
      ..syncBookmark = picked['bookmark'] as String?
      ..syncFolderName = picked['name'] as String?;
    await store.save();
    return true;
  }

  static bool ready(OrbitSettings s) => s.syncBookmark != null;

  Future<void> syncIfEnabled(OrbitStore store) async {
    final s = store.settings;
    if (!s.syncEnabled || !ready(s)) return;
    await syncNow(store);
  }

  Future<void> syncNow(OrbitStore store) async {
    if (busy || !ready(store.settings)) return;
    final bookmark = store.settings.syncBookmark!;
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final opened = await _channel.invokeMapMethod<String, Object?>(
        'open',
        bookmark,
      );
      final path = opened?['path'] as String?;
      if (path == null) {
        lastError = 'Retrova can no longer open that folder. Choose it again.';
        return;
      }
      final fresh = opened?['bookmark'] as String?;
      if (fresh != null) store.settings.syncBookmark = fresh;
      final remote = Directory('$path/Retrova Library');
      await remote.create(recursive: true);
      await _channel.invokeMethod('prepare', remote.path);
      lastReport = await LibrarySync(store, FolderRemote(remote)).run();
      store.settings.lastSync = DateTime.now();
      await store.save();
    } on FileSystemException catch (e) {
      lastError = e.message;
    } on SyncException catch (e) {
      lastError = e.message;
    } on PlatformException catch (e) {
      lastError = e.message;
    } on MissingPluginException {
      lastError = 'Sync needs iOS.';
    } finally {
      try {
        await _channel.invokeMethod('close');
      } on MissingPluginException catch (_) {
      }
      busy = false;
      notifyListeners();
    }
  }
}
