import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';

/// A version on the App Store that is newer than this one.
class StoreRelease {
  const StoreRelease({required this.version, required this.since});
  final String version;
  final DateTime since;

  /// A new version can take up to a day to reach every country's store. Until
  /// then the update may not be there to get, so it can be put off.
  bool get required =>
      DateTime.now().difference(since) > const Duration(hours: 24);
}

class AppStore {
  AppStore._();
  static final instance = AppStore._();

  static const _channel = MethodChannel('orbit/store');
  static const _every = Duration(hours: 6);

  /// For trying the update screen before there is an update.
  static const _testLookup = kDebugMode
      ? String.fromEnvironment('ORBIT_LOOKUP')
      : '';

  String _system = '';
  DateTime? _checked;
  bool _checking = false;

  /// Set when this version has to be, or can be, replaced.
  final update = ValueNotifier<StoreRelease?>(null);

  /// Whether the app is on the App Store at all: before that its page, and so
  /// the place to write a review, does not exist.
  final listed = ValueNotifier<bool>(false);

  Future<void> init() async {
    final info = await _channel.invokeMapMethod<String, String>('info');
    appVersion = info?['version'] ?? appVersion;
    _system = info?['system'] ?? '';
  }

  /// Asks the US App Store for the newest version. Says nothing when there is
  /// no answer, so the app always works offline.
  Future<void> check() async {
    final last = _checked;
    if (_checking || last != null && DateTime.now().difference(last) < _every) {
      return;
    }
    _checking = true;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(
        Uri.parse(
          _testLookup.isNotEmpty
              ? _testLookup
              // The changing last part gets past copies kept along the way.
              : 'https://itunes.apple.com/lookup?id=$appStoreId&country=us'
                    '&t=${DateTime.now().millisecondsSinceEpoch ~/ 3600000}',
        ),
      );
      final answer = await request.close().timeout(const Duration(seconds: 10));
      if (answer.statusCode != 200) return;
      final text = await utf8
          .decodeStream(answer)
          .timeout(const Duration(seconds: 10));
      final found = (jsonDecode(text) as Map)['results'] as List;
      _checked = DateTime.now();
      if (found.isEmpty) return;
      listed.value = true;
      update.value = newer(
        found.first as Map,
        installed: appVersion,
        system: _system,
      );
    } on Exception catch (e) {
      debugPrint('App Store lookup: $e');
    } on TypeError catch (e) {
      debugPrint('App Store lookup: $e');
    } finally {
      client.close(force: true);
      _checking = false;
    }
  }

  @visibleForTesting
  static StoreRelease? newer(
    Map<dynamic, dynamic> app, {
    required String installed,
    required String system,
  }) {
    final version = app['version'];
    if (version is! String || compareVersions(version, installed) <= 0) {
      return null;
    }
    // This device could never install it.
    final needs = app['minimumOsVersion'];
    if (needs is String && compareVersions(needs, system) > 0) return null;
    final since = DateTime.tryParse('${app['currentVersionReleaseDate']}');
    return StoreRelease(version: version, since: since ?? DateTime.now());
  }

  /// Part by part as numbers, so 1.10 comes after 1.9 and 1.0 equals 1.0.0.
  /// Anything that is not a version counts as equal.
  static int compareVersions(String a, String b) {
    List<int?> parts(String v) =>
        v.trim().split('.').map(int.tryParse).toList();
    final x = parts(a), y = parts(b);
    if (x.contains(null) || y.contains(null)) return 0;
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i]! : 0) - (i < y.length ? y[i]! : 0);
      if (d != 0) return d;
    }
    return 0;
  }

  Future<void> openPage() => _open('');

  Future<void> writeReview() => _open('?action=write-review');

  Future<void> _open(String query) => launchUrl(
    Uri.parse('https://apps.apple.com/app/id$appStoreId$query'),
    mode: LaunchMode.externalApplication,
  );

  /// Apple's own rating request. iOS decides whether it appears: at most three
  /// times a year, and never if the player turned it off.
  Future<void> askForRating() => _channel.invokeMethod<void>('rate');
}
