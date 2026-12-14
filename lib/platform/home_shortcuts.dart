import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../ui/game/game_screen.dart';
import '../ui/widgets/motion.dart';

class HomeShortcuts {
  HomeShortcuts._();
  static final instance = HomeShortcuts._();

  static const _channel = MethodChannel('orbit/shortcuts');
  static const _max = 4;

  late OrbitStore _store;
  late GlobalKey<NavigatorState> _navigator;
  String _published = '';
  String? _lastOpened;
  DateTime _lastOpenedAt = DateTime(0);

  Future<void> init(
    OrbitStore store,
    GlobalKey<NavigatorState> navigator,
  ) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _store = store;
    _navigator = navigator;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') _open(call.arguments as String?);
    });
    store.addListener(_publish);
    _publish();
    try {
      final pending = await _channel.invokeMethod<String>('pending');
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(pending));
    } on MissingPluginException catch (_) {
    }
  }

  void _publish() {
    final games = _store.settings.recentShortcuts
        ? (_store.games.where((g) => g.lastPlayed != null).toList()
                ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!)))
              .take(_max)
              .toList()
        : const [];
    final items = [
      for (final g in games)
        {'id': g.id, 'title': g.name, 'subtitle': g.system.shortName},
    ];
    final key = items.map((e) => '${e['id']}|${e['title']}').join(',');
    if (key == _published) return;
    _published = key;
    _channel.invokeMethod('set', items).catchError((_) => null);
  }

  void _open(String? id) {
    if (id == null) return;
    final now = DateTime.now();
    if (id == _lastOpened && now.difference(_lastOpenedAt).inSeconds < 3) {
      return;
    }
    _lastOpened = id;
    _lastOpenedAt = now;
    final game = _store.gameById(id);
    final nav = _navigator.currentState;
    if (game == null || nav == null) return;
    nav.popUntil((r) => r.isFirst);
    nav.push(ZoomRoute(builder: (_) => GameScreen(game: game)));
  }
}
