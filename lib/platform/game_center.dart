import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../challenge/challenge.dart';
import '../data/store.dart';

enum GameCenterTrouble { signedOut, noBoards }

/// Apple's leaderboards and achievements, for the games that come with
/// Retrova only. Nothing happens before the player opens them once.
class GameCenter {
  GameCenter._();
  static final instance = GameCenter._();
  static const _channel = MethodChannel('orbit/gamecenter');

  static const _prefix = 'com.mxt.retroGameEmulator';
  static String leaderboard(FeaturedGame f) => '$_prefix.${f.id}';

  /// Reached with one run, by game.
  static const _goals = {'signal': 200, 'comet': 400, 'echo': 225};

  bool _in = false;

  /// Signs in. Only [ask] lets Game Center show its own sign-in.
  Future<String?> signIn({required bool ask}) async {
    try {
      final name = await _channel.invokeMethod<String>('signIn', ask);
      _in = name != null;
      return name;
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Game Center: ${e.message}');
      return null;
    }
  }

  Future<void> start(OrbitStore store) async {
    if (store.settings.gameCenter) await signIn(ask: false);
  }

  /// Opens the leaderboards. Returns why that did not work, or null.
  Future<GameCenterTrouble?> open(OrbitStore store) async {
    if (await signIn(ask: true) == null) return GameCenterTrouble.signedOut;
    if (!store.settings.gameCenter) {
      store.settings.gameCenter = true;
      await store.save();
      for (final f in await FeaturedGame.catalog()) {
        final best = store.settings.bests[f.id];
        if (best != null) await _send(f, best.score);
      }
    }
    return await _call('show') == true ? null : GameCenterTrouble.noBoards;
  }

  /// After a run by one player.
  Future<void> ran(
    OrbitStore store,
    FeaturedGame f,
    int score, {
    required bool won,
  }) async {
    if (!_in || !store.settings.gameCenter) return;
    await _send(f, score);
    await achieve('first');
    if (won) await achieve('rival');
  }

  Future<void> _send(FeaturedGame f, int score) async {
    if (score > 0) {
      await _call('score', {'board': leaderboard(f), 'score': score});
    }
    if (score >= (_goals[f.id] ?? 1 << 30)) await achieve(f.id);
  }

  Future<void> achieve(String id) async {
    if (_in) await _call('achieve', '$_prefix.achievement.$id');
  }

  Future<Object?> _call(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<Object?>(method, argument);
    } on MissingPluginException {
      // Not on this system.
    } on PlatformException catch (e) {
      debugPrint('Game Center: $method: ${e.message}');
    }
    return null;
  }
}
