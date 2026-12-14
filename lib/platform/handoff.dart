import 'dart:async';

import 'package:archive/archive.dart' show getCrc32;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../ui/game/game_screen.dart';
import '../ui/widgets/dialogs.dart';
import '../ui/widgets/motion.dart';

class Handoff {
  Handoff._();
  static final instance = Handoff._();
  static const _channel = MethodChannel('orbit/handoff');

  OrbitStore? _store;
  GlobalKey<NavigatorState>? _navigator;

  Future<Uint8List?> Function()? snapshot;

  static String keyFor(GameSystem system, Uint8List rom) =>
      '${system.name}:${rom.length}:${getCrc32(rom).toRadixString(16)}';

  Future<void> init(OrbitStore store, GlobalKey<NavigatorState> nav) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _store = store;
    _navigator = nav;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'snapshot':
          return await snapshot?.call();
        case 'continue':
          await _continue(call.arguments as Map);
      }
      return null;
    });
    try {
      final pending = await _channel.invokeMapMethod<String, Object?>(
        'pending',
      );
      if (pending != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _continue(pending));
      }
    } on MissingPluginException catch (_) {
    }
  }

  Future<void> advertise(Game game, Uint8List rom) async {
    try {
      await _channel.invokeMethod('advertise', {
        'key': keyFor(game.system, rom),
        'name': game.name,
      });
    } on MissingPluginException catch (_) {
    }
  }

  Future<void> stop() async {
    try {
      await _channel.invokeMethod('stop');
    } on MissingPluginException catch (_) {
    }
  }

  Future<Game?> _find(String key) async {
    final store = _store;
    if (store == null) return null;
    final parts = key.split(':');
    if (parts.length != 3) return null;
    final size = int.tryParse(parts[1]);
    for (final g in store.games) {
      if (g.system.name != parts[0]) continue;
      final f = store.romFile(g);
      if (!await f.exists() || await f.length() != size) continue;
      final rom = await f.readAsBytes();
      if (keyFor(g.system, rom) == key) return g;
    }
    return null;
  }

  Future<void> _continue(Map<dynamic, dynamic> args) async {
    final nav = _navigator?.currentState;
    if (nav == null) return;
    final key = args['key'] as String? ?? '';
    final name = args['name'] as String? ?? 'this game';
    final state = args['state'];
    final game = await _find(key);
    if (game == null) {
      final ctx = _navigator?.currentContext;
      if (ctx != null && ctx.mounted) {
        unawaited(
          inform(
            ctx,
            'Game Not Found',
            'Add $name to Retrova on this device to continue playing it here.',
          ),
        );
      }
      return;
    }
    nav.popUntil((r) => r.isFirst);
    unawaited(
      nav.push(
        ZoomRoute(
          builder: (_) => GameScreen(
            game: game,
            initialState: state is Uint8List && state.isNotEmpty ? state : null,
          ),
        ),
      ),
    );
  }
}
