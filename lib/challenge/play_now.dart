import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../ui/game/game_screen.dart';
import '../ui/widgets/dialogs.dart';
import 'challenge.dart';
import '../ui/widgets/motion.dart';

Future<Game> installFeatured(OrbitStore store, FeaturedGame f) async {
  final have = store.gameById(f.gameId);
  final ext = f.rom.split('.').last;
  final game =
      have ??
      Game(
        id: f.gameId,
        name: f.title,
        system: f.system,
        fileName: '${f.gameId}.$ext',
        addedAt: DateTime.now(),
      );
  final file = store.romFile(game);
  final rom = await f.romBytes();
  if (!await file.exists() || !listEquals(await file.readAsBytes(), rom)) {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(rom);
  }
  if (have == null) {
    store.games.add(game);
    await store.save();
  }
  return game;
}

/// Brings the games that came with an older version of the app up to date.
Future<void> refreshFeatured(OrbitStore store) async {
  for (final f in await FeaturedGame.catalog()) {
    if (store.gameById(f.gameId) == null) continue;
    try {
      await installFeatured(store, f);
    } on FileSystemException catch (e) {
      // A full disk must not keep the app from opening.
      store.log('${f.title}: $e');
    }
  }
}

Future<FinishedRun?> playPartyTurn(
  BuildContext context,
  FeaturedGame f,
  PartyTurn turn,
) async {
  final game = await installFeatured(StoreScope.read(context), f);
  if (!context.mounted) return null;
  return Navigator.of(context).push(
    ZoomRoute<FinishedRun>(
      builder: (_) => GameScreen(game: game, featured: f, turn: turn),
    ),
  );
}

Future<void> playNow(
  BuildContext context, {
  Challenge? challenge,
  FeaturedGame? game,
}) async {
  final store = StoreScope.read(context);
  final catalog = await FeaturedGame.catalog();
  if (!context.mounted || catalog.isEmpty) return;
  final index = challenge?.game ?? game?.index ?? 0;
  if (index >= catalog.length) {
    await inform(
      context,
      'Another Game',
      "This challenge is for a game this version of Retrova doesn't have.",
    );
    return;
  }
  final featured = catalog[index];
  final file = await installFeatured(store, featured);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    ZoomRoute<void>(
      from: zoomSource(context),
      builder: (_) =>
          GameScreen(game: file, featured: featured, challenge: challenge),
    ),
  );
}
