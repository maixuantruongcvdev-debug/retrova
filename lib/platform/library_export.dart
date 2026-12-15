import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../challenge/challenge.dart';
import '../challenge/play_now.dart';
import '../data/store.dart';
import '../ui/game/game_screen.dart';
import '../ui/library/game_tiles.dart';
import '../ui/widgets/dialogs.dart';
import '../models/models.dart';

class LibraryExport {
  LibraryExport._();
  static final instance = LibraryExport._();
  static const _channel = MethodChannel('orbit/links');

  late OrbitStore _store;
  GlobalKey<NavigatorState>? _navigator;

  Future<void> Function(BuildContext, String id)? openSkin;

  Future<void> init(
    OrbitStore store, {
    GlobalKey<NavigatorState>? navigator,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _store = store;
    _navigator = navigator;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') await handle(call.arguments as String);
    });
    try {
      final pending = await _channel.invokeListMethod<String>('pending');
      for (final link in pending ?? const <String>[]) {
        await handle(link);
      }
    } on MissingPluginException catch (_) {}
  }

  /// From the widget, Siri and Shortcuts: `continue` opens a game where it was
  /// left, the last one without [id]; `run` starts a timed challenge.
  Future<void> _play(String host, String? id) async {
    final game = id == null || host == 'run'
        ? _store.recentlyPlayed.firstOrNull
        : _store.gameById(id);
    final nav = _navigator?.currentState;
    if (nav == null) return;
    final open = GameScreenState.current;
    if (host == 'continue' && open != null && open.widget.game.id == game?.id) {
      return;
    }
    await open?.close();
    nav.popUntil((r) => r.isFirst);
    final context = _navigator?.currentContext;
    if (context == null || !context.mounted) return;
    if (host == 'continue' && game != null) {
      final state = _store.statesFor(game.id, kind: StateKind.auto).firstOrNull;
      unawaited(openGame(context, game, stateId: state?.id));
      return;
    }
    final catalog = await FeaturedGame.catalog();
    if (!context.mounted) return;
    unawaited(
      playNow(
        context,
        game: catalog.where((f) => f.id == id).firstOrNull ?? catalog.first,
      ),
    );
  }

  static Uri? reply(Uri request, List<Game> games, {required bool enabled}) {
    if (!enabled || request.host.toLowerCase() != 'gameinfo') return null;
    final scheme = request.queryParameters['scheme'];
    if (scheme == null ||
        !RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*$').hasMatch(scheme) ||
        scheme.toLowerCase() == 'retrova') {
      return null;
    }
    final payload = base64Url
        .encode(utf8.encode(jsonEncode([for (final g in games) _entry(g)])))
        .replaceAll('=', '');
    return Uri.parse('$scheme://retrova?games=$payload');
  }

  static Map<String, Object?> _entry(Game g) => {
    'identifier': g.id,
    'name': g.name,
    'gameType': g.system.name,
    'system': g.system.fullName,
    'url': 'retrova:///play/${g.id}',
  };

  Future<void> handle(String link) async {
    final request = Uri.tryParse(link);
    if (request == null) return;
    final host = request.host.toLowerCase();
    if (host == 'link') {
      final game = GameScreenState.current;
      final code = request.pathSegments.firstOrNull;
      if (code == null) return;
      if (game != null && game.core.supportsLink) {
        await game.joinRoom(code);
      } else {
        final context = _navigator?.currentContext;
        if (context != null && context.mounted) {
          await inform(
            context,
            'Open the Game First',
            'Open the same game your friend is playing, then tap the link '
                'again (or Link Cable › Join Room › $code).',
          );
        }
      }
      return;
    }
    if (host == 'continue' || host == 'run') {
      await _play(host, request.pathSegments.firstOrNull);
      return;
    }
    if (host == 'challenge' || host == 'skin') {
      final nav = _navigator?.currentState;
      if (nav == null) return;
      await GameScreenState.current?.close();
      nav.popUntil((r) => r.isFirst);
      final context = _navigator?.currentContext;
      if (context == null || !context.mounted) return;
      if (host == 'challenge') {
        final c = Challenge.fromLink(request);
        if (c != null) unawaited(playNow(context, challenge: c));
      } else if (request.pathSegments.isNotEmpty) {
        final open = openSkin;
        if (open != null) unawaited(open(context, request.pathSegments.first));
      }
      return;
    }
    final answer = reply(
      request,
      _store.games,
      enabled: _store.settings.libraryExport,
    );
    if (answer != null) {
      await launchUrl(answer, mode: LaunchMode.externalApplication);
    }
  }
}
