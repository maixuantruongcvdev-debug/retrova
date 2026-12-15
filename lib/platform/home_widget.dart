import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../challenge/challenge.dart';
import '../data/store.dart';
import '../models/models.dart';
import '../ui/library/game_tiles.dart' show FeaturedCoverPainter;

/// Tells the Home Screen widget which game was played last and the best
/// scores. They stay on the device, in a folder only Retrova's own parts see.
class HomeWidget {
  HomeWidget._();
  static final instance = HomeWidget._();
  static const _channel = MethodChannel('orbit/widget');

  OrbitStore? _store;
  String _sent = '';
  Timer? _wait;

  void init(OrbitStore store) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _store = store;
    store.addListener(_later);
    _later();
  }

  // Saving a game changes the store several times in a row.
  void _later() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 800), _send);
  }

  Future<void> _send() async {
    final store = _store!;
    final game = store.recentlyPlayed.firstOrNull;
    final state = game == null
        ? null
        : store.statesFor(game.id, kind: StateKind.auto).firstOrNull;
    final bests = [
      for (final f in await FeaturedGame.catalog())
        {
          'id': f.id,
          'title': f.title,
          'score': store.settings.bests[f.id]?.score ?? 0,
        },
    ];
    final key = '${game?.id}|${game?.name}|${state?.id}|$bests';
    if (key == _sent) return;
    _sent = key;
    Uint8List? picture;
    if (game != null) {
      for (final f in [
        if (state != null) store.stateThumb(state),
        if (game.artworkPath != null) File(game.artworkPath!),
        store.previewFile(game.id),
      ]) {
        if (await f.exists()) {
          picture = await f.readAsBytes();
          break;
        }
      }
      if (picture == null && game.id.startsWith('featured-')) {
        picture = await _drawn(game.id);
      }
    }
    try {
      await _channel.invokeMethod<void>('set', {
        if (game != null) ...{
          'id': game.id,
          'name': game.name,
          'system': game.system.shortName,
          'picture': ?picture,
        },
        'bests': bests,
      });
    } on MissingPluginException {
      // Not on this system.
    }
  }

  static Future<Uint8List?> _drawn(String id) async {
    final rec = ui.PictureRecorder();
    FeaturedCoverPainter(id).paint(ui.Canvas(rec), const ui.Size(320, 320));
    final image = await rec.endRecording().toImage(320, 320);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png?.buffer.asUint8List();
  }
}
