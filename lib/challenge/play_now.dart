import 'package:flutter/cupertino.dart';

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
  if (!await file.exists() || await file.length() != rom.length) {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(rom);
  }
  if (have == null) {
    store.games.add(game);
    await store.save();
  }
  return game;
}

Future<void> playNow(BuildContext context, {Challenge? challenge}) async {
  final store = StoreScope.read(context);
  final catalog = await FeaturedGame.catalog();
  if (!context.mounted || catalog.isEmpty) return;
  final index = challenge?.game ?? 0;
  if (index >= catalog.length) {
    await inform(
      context,
      'Another Game',
      "This challenge is for a game this version of Retrova doesn't have.",
    );
    return;
  }
  final featured = catalog[index];
  final game = await installFeatured(store, featured);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    ZoomRoute<void>(
      from: zoomSource(context),
      builder: (_) =>
          GameScreen(game: game, featured: featured, challenge: challenge),
    ),
  );
}
