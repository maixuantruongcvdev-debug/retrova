import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/skin_themes.dart';
import '../../skins/retro_skins.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';
import 'game_tiles.dart' show GameCover;
import 'games_database_page.dart';

Future<void> pickArtwork(BuildContext context, OrbitStore store, Game g) async {
  final source = await showActionSheet(
    context,
    title: 'Change Artwork',
    actions: [
      const SheetAction('clipboard', 'Clipboard'),
      const SheetAction('photos', 'Photo Library'),
      const SheetAction('database', 'Games Database'),
      const SheetAction('files', 'Files'),
      if (g.artworkPath != null)
        const SheetAction('reset', 'Use Generated Cover', destructive: true),
    ],
  );
  if (source == null) return;
  if (source == 'clipboard') {
    Uint8List? png;
    try {
      png = await const MethodChannel('orbit/pasteboard')
          .invokeMethod<Uint8List>('image');
    } on MissingPluginException {
      png = null;
    }
    if (png == null) {
      if (context.mounted) {
        await inform(
          context,
          'No Picture Copied',
          'Copy an image first, then try again.',
        );
      }
      return;
    }
    await store.setArtwork(g, png);
    return;
  }
  if (source == 'database') {
    if (!context.mounted) return;
    final entry = await pickFromGamesDatabase(context, store.gamesDatabase, g);
    if (entry == null) return;
    final png = await store.gamesDatabase.download(entry);
    if (png == null) {
      if (context.mounted) {
        await inform(
          context,
          'Download Failed',
          'The artwork could not be downloaded. Try again later.',
        );
      }
      return;
    }
    await store.setArtwork(g, png);
    return;
  }
  if (source == 'reset') {
    g.artworkPath = null;
    await store.save();
    return;
  }
  final picked = await FilePicker.pickFiles(
    type: source == 'photos' ? FileType.image : FileType.any,
  );
  final path = picked.firstOrNull?.path;
  if (path == null) return;
  await store.setArtwork(g, await File(path).readAsBytes());
}

final skinThemes = [for (final t in SkinTheme.all) t.name];

class GameSettingsScreen extends StatelessWidget {
  const GameSettingsScreen({super.key, required this.game});
  final Game game;

  static const _speeds = <double?>[null, 2, 3, 4, 8];
  static String _label(double? sp) =>
      sp == null ? 'Default' : '${sp.toStringAsFixed(0)}×';

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final retro = RetroSkin.forSystem(game.system);
    final systemLook =
        store.settings.systemSkins[game.system.name] ??
        RetroSkin.classicFor(game.system).id;
    final added = game.addedAt;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: CupertinoUserInterfaceLevel(
        data: CupertinoUserInterfaceLevelData.base,
        child: ListView(
          padding: const EdgeInsets.only(top: 18, bottom: 60),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 16, 0),
              child: Row(children: [Spacer(), SheetCloseButton()]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    height: 96,
                    child: GameCover(game: game, radius: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            height: 1.1,
                            color: CupertinoColors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          game.system.fullName,
                          style: const TextStyle(fontSize: 15, color: Kit.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _Fact('Core', game.system.coreName),
                  const SizedBox(width: 8),
                  _Fact('Added', '${added.day}/${added.month}/${added.year}'),
                  const SizedBox(width: 8),
                  _Fact(
                    'Speed',
                    game.fastForwardSpeed == null
                        ? '${store.settings.fastForwardFor(game).toStringAsFixed(0)}×'
                        : _label(game.fastForwardSpeed),
                  ),
                ],
              ),
            ),
            const KitLabel('Controller Look'),
            SizedBox(
              height: 136,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _LookCard(
                    name: 'Same as System',
                    selected: game.skinId == null,
                    preview: RetroSkinPreview(
                      skin:
                          RetroSkin.byId(systemLook) ??
                          RetroSkin.classicFor(game.system),
                    ),
                    onTap: () {
                      game.skinId = null;
                      store.save();
                    },
                  ),
                  for (final k in retro)
                    _LookCard(
                      name: k.name,
                      selected: game.skinId == k.id,
                      preview: RetroSkinPreview(skin: k),
                      onTap: () {
                        game.skinId = k.id;
                        store.save();
                      },
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 8, 22, 0),
              child: Text(
                'Overrides the look chosen in Settings for this game only.',
                style: TextStyle(fontSize: 13, color: Kit.faint),
              ),
            ),
            const KitLabel('Play'),
            KitGroup(
              children: [
                KitRow(
                  symbol: 'gamecontroller.fill',
                  fallback: CupertinoIcons.game_controller_solid,
                  title: 'With a Controller',
                  trailing: ChoiceButton<String>(
                    title: 'Controller Skin',
                    label:
                        store.skins.byId(game.controllerSkinId)?.name ??
                        'Default',
                    items: [
                      Choice(
                        'System Default',
                        '',
                        selected: game.controllerSkinId == null,
                      ),
                      for (final skin in store.skins.all())
                        if (skin.system == game.system)
                          Choice(
                            skin.name,
                            skin.id,
                            selected: game.controllerSkinId == skin.id,
                          ),
                    ],
                    onSelected: (id) {
                      game.controllerSkinId = id.isEmpty ? null : id;
                      store.save();
                    },
                  ),
                ),
                KitRow(
                  symbol: 'forward.fill',
                  fallback: CupertinoIcons.forward_fill,
                  title: 'Fast Forward',
                  trailing: ChoiceButton<double>(
                    title: 'Fast Forward Speed',
                    label: game.fastForwardSpeed == null
                        ? 'Default'
                        : _label(game.fastForwardSpeed),
                    items: [
                      for (final sp in _speeds)
                        Choice(
                          _label(sp),
                          sp ?? 0,
                          selected: game.fastForwardSpeed == sp,
                        ),
                    ],
                    onSelected: (value) {
                      game.fastForwardSpeed = value == 0 ? null : value;
                      store.save();
                    },
                  ),
                ),
                if (game.system == GameSystem.nds)
                  KitRow(
                    symbol: 'square.on.square',
                    fallback: CupertinoIcons.square_on_square,
                    title: 'Slot 2 (GBA)',
                    trailing: ChoiceButton<String>(
                      title: 'Inserted GBA Game',
                      label:
                          store.gameById(game.slot2GameId ?? '')?.name ??
                          'None',
                      items: [
                        Choice('None', '', selected: game.slot2GameId == null),
                        for (final g in store.games)
                          if (g.system == GameSystem.gba)
                            Choice(
                              g.name,
                              g.id,
                              selected: game.slot2GameId == g.id,
                            ),
                      ],
                      onSelected: (id) {
                        game.slot2GameId = id.isEmpty ? null : id;
                        store.save();
                      },
                    ),
                  ),
                if (game.system == GameSystem.n64)
                  KitRow(
                    symbol: 'cpu',
                    fallback: CupertinoIcons.cube_box,
                    title: 'OpenGL ES 2.0',
                    trailing: AdaptiveSwitch(
                      value: game.n64Gles2,
                      activeColor: OrbitColors.glow,
                      onChanged: (v) {
                        game.n64Gles2 = v;
                        store.save();
                      },
                    ),
                  ),
              ],
            ),
            if (game.system == GameSystem.nds || game.system == GameSystem.n64)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                child: Text(
                  game.system == GameSystem.nds
                      ? 'Slot 2 holds a Game Boy Advance game for DS games '
                            'that read from it. Applies the next time the '
                            'game starts.'
                      : 'Turn on OpenGL ES 2.0 if this game shows black '
                            'textures, flickers or crashes.',
                  style: const TextStyle(fontSize: 13, color: Kit.faint),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: OrbitCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Kit.faint,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: CupertinoColors.white,
            ),
          ),
        ],
      ),
    ),
  );
}

class _LookCard extends StatelessWidget {
  const _LookCard({
    required this.name,
    required this.selected,
    required this.preview,
    required this.onTap,
  });
  final String name;
  final bool selected;
  final Widget preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 10),
    child: Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 156,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 106,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? OrbitColors.glow
                        : const Color(0x00000000),
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AbsorbPointer(child: SizedBox.expand(child: preview)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? OrbitColors.glow : CupertinoColors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
