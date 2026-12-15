import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../challenge/challenge.dart';
import '../../data/cover_maker.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../platform/windows.dart';
import '../game/game_screen.dart';
import '../states/save_states_screen.dart';
import '../widgets/dialogs.dart';
import 'artwork_picker.dart';
import '../../data/patcher.dart';
import '../../data/save_transfer.dart';
import '../../ui/widgets/motion.dart';
import '../../ui/widgets/orbit_sheet.dart';

Future<void> openGame(BuildContext context, Game g, {String? stateId}) {
  final from = zoomSource(context);
  return Navigator.of(context, rootNavigator: true).push(
    ZoomRoute(
      from: from,
      builder: (_) => GameScreen(game: g, loadStateId: stateId),
    ),
  );
}

/// The cover of a game that comes with Retrova, whether or not it was played.
class FeaturedCover extends StatelessWidget {
  const FeaturedCover(this.game, {super.key, this.radius = 16});
  final FeaturedGame game;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: CustomPaint(
      painter: FeaturedCoverPainter(game.id),
      child: const SizedBox.expand(),
    ),
  );
}

class GameCover extends StatelessWidget {
  const GameCover({super.key, required this.game, this.radius = 16});
  final Game game;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final drawn = CoverMaker.drawn(game);
    final art = game.artworkPath != null
        ? File(game.artworkPath!)
        : !drawn && store.previews.contains(game.id)
        ? store.previewFile(game.id)
        : null;
    final making = art == null && CoverMaker.instance.expects(game);
    final generated = CustomPaint(
      painter: drawn
          ? FeaturedCoverPainter(game.id)
          : _PixelCoverPainter(game.name, game.system.tint, blank: making),
      child: making
          ? const Center(
              child: CupertinoActivityIndicator(color: CupertinoColors.white),
            )
          : const SizedBox.expand(),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        // Keeps the edge of an all-black cover visible on the black library.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x1FFFFFFF), width: 0.5),
        ),
        child: art == null
            ? generated
            : Image.file(
                art,
                fit: BoxFit.cover,
                cacheWidth: 600,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => generated,
              ),
      ),
    );
  }
}

/// The games that come with Retrova, as 8-bit title screens.
class FeaturedCoverPainter extends CustomPainter {
  const FeaturedCoverPainter(this.id);

  /// Of the [FeaturedGame], or of its [Game].
  final String id;

  static const _colors = {
    '*': Color(0xFFF4F4FF),
    '+': Color(0xFF6F78C8),
    '.': Color(0xFF0B0B2A),
    'A': Color(0xFF8F6A1E),
    'B': Color(0xFF3CD0FF),
    'G': Color(0xFF5A6078),
    'L': Color(0xFF2BE36B),
    'O': Color(0xFFE2571E),
    'P': Color(0xFFB896FF),
    'Q': Color(0xFF7B4DE0),
    'R': Color(0xFF8E2232),
    'S': Color(0xFFFF5CD0),
    'W': Color(0xFFFFF4D0),
    'Y': Color(0xFFFFC83D),
    'a': Color(0xFF5E4312),
    'b': Color(0xFF0F8FC0),
    'c': Color(0xFFF4F4FF),
    'd': Color(0xFF23233F),
    'f': Color(0xFFFF8A3D),
    'g': Color(0xFF343A52),
    'h': Color(0xFF9AA3C0),
    'k': Color(0xFF05050F),
    'l': Color(0xFF12A548),
    'n': Color(0xFF17174A),
    'o': Color(0xFFB8391C),
    'q': Color(0xFF4A2AA0),
    'r': Color(0xFF5E1422),
    's': Color(0xFFB0208C),
    'w': Color(0xFFD6FFE0),
    'y': Color(0xFFB06A00),
  };

  static const _signal = [
    '.................+..............',
    '.........+..................*...',
    '..+...................+.........',
    '................................',
    '....WWW.W..WWW.W..W..WW..W......',
    '...WOOO.W.WOOO.WW.W.WOOW.W......',
    '...YYY..Y.Y....YYYY.Y..Y.Y......',
    '...OYYY.Y.Y.YY.YOYY.YYYY.Y......',
    '....OOY.Y.Y.OY.Y.OY.YOOY.Y......',
    '...YYYO.Y.OYYY.Y..Y.Y..Y.YYYY.+.',
    '...OOO..O..OOO.O..O.O..O.OOOO...',
    '.*..............................',
    'n.n.n.n.n.n.n.n.n.n.n.n.n.n.n.n.',
    'nnnkkkkkkkkkkkkkkkkkkkkkkkkkknnn',
    'nnkhhhhhhhhhhhhhhhhhhhhhhhhhhknn',
    'nnkGgkkkkkkggkkkkkkggkkkkkkggknn',
    'nnkGkkRRRRkkkkAAAAkkkkLLLLkkgknn',
    'nnkGkRRRRRrkkAAAAAakkLwwLLlkgknn',
    'nnkGkRRRRRrkkAAAAAakkLwLLLlkgknn',
    'nnkGkRRRRRrkkAAAAAakkLLLLLlkgknn',
    'nnkGkrrrrrrkkaaaaaakkllllllkgknn',
    'nnkGkkrrrrkkkkaaaakkkkllllkkgknn',
    'nnkGgkkkkkkggkkkkkkggkkkkkkggknn',
    'nnkGgggggggggggggggggggggggggknn',
    'nnnkkkkkkkkkkkkkkkkkkkkkkkkkknnn',
    'nnnnnnnGhnnnnnnnnnnnnnnGhnnnnnnn',
    'nnnnnnnGhnnnnnnnnnnnnnnGhnnnnnnn',
    'dddddddddddddddddddddddddddddddd',
    'cckkcckkcckkcckkcckkcckkcckkcckk',
    'cckkcckkcckkcckkcckkcckkcckkcckk',
    'kkcckkcckkcckkcckkcckkcckkcckkcc',
    'kkcckkcckkcckkcckkcckkcckkcckkcc',
  ];

  static const _comet = [
    '......................*......*..',
    '.........................*......',
    '....WWW..WW..W...W.WWWW.WWWWW...',
    '.+.YOOO.YOOY.YY.YY.YOOO.OOYOO...',
    '...Y....Y..Y.YOYOY.YYY....Y.....',
    '...Y....Y..Y.Y.O.Y.YOO....Y.....',
    '...OOOO.OOOO.O...O.OOOO...O+...f',
    '....OOO..OO..O...O.OOOO...O.+of.',
    '......................*....oofo.',
    '..........................oofo..',
    '+.......................ooofoo..',
    '...............*.......ooffoo...',
    '+....................ooofffo....',
    '...................YYoofffoo....',
    '..+.*......+.....YYYYYYffoo.....',
    '+...............YYYYYYYYoo......',
    '................YYWWYYYYoo......',
    '...............YYWWWYYYYY.......',
    '...............YYWWWYYYYY.......',
    '*...............YYYYYYYY.+......',
    '.......P........YYYYYYYY........',
    '......PWP........YYYYYY.........',
    '......PWP..........YY..*........',
    '.....PPPPP.....*................',
    '....PPPPPPP.....................',
    '....P.oOo.P...............*.....',
    '................................',
    '................................',
    '........PPPPPPPPPPPPPPPP........',
    '....PPPPQQQQQQQQQQQQQQQQPPPP....',
    '..PPPQQQQQQqqqqqqqqqqQQQQQQPPP..',
    'PPQQQQQqqqqqqqqqqqqqqqqqqQQQQQPP',
  ];

  static const _echo = [
    '.nn.......nnnnnnnnnnnn.......nn.',
    'n......nnn............nnn......n',
    '.....nWWWW..WWW.W..W..WW.nn.....',
    '....n.YOOO.YOOO.Y..Y.YOOY..n....',
    '..nn..YYY.nYnnnnYYYYnY..Y...nn..',
    '.nn...YOOn.Y....YOOY.YnnY....nn.',
    'nn....OOOO.OOOO.O..O.OOOOn....nn',
    'n....nOOOO..OOO.O..O..OO.nn....n',
    '....n......nnnnnnnnnn......n....',
    '...n.....nn..........nn.....n...',
    '..nn....n..............n....nn..',
    '..n....n......BBBB......n....n..',
    '.n....n.....nBB**Bbn.....n....n.',
    '.n...n....nn.B****b.nn....n...n.',
    'n...nn...nn..BB**Bb..nn...nn...n',
    'n...n....n...BB**Bb...n....n...n',
    'n...n...n.....bbbb.....n...n...n',
    '...n....n..............n....n...',
    '...n...SSSS..........LLLL...n...',
    '...n..SS*SSs........LLL*Ll..n...',
    '...n..S****s...hh...L****l..n...',
    '...n..S****s...hh...L****l..n...',
    '...n..SS*SSs........LLL*Ll..n...',
    '...n...ssss..........llll...n...',
    'n...n...n..............n...n...n',
    'n...n....n....YYYY....n....n...n',
    'n...nn...nn..YY**Yy..nn...nn...n',
    '.n...n....nn.YY**Yy.nn....n...n.',
    '.n....n.....nY****yn.....n....n.',
    '..n....n.....YY**Yy.....n....n..',
    '..nn....n.....yyyy.....n....nn..',
    '...n.....nn..........nn.....n...',
  ];

  List<String> get _rows => switch (id.replaceFirst('featured-', '')) {
    'comet' => _comet,
    'echo' => _echo,
    _ => _signal,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final rows = _rows;
    final w = size.width / rows.first.length, h = size.height / rows.length;
    final paint = Paint()..isAntiAlias = false;
    for (final (y, row) in rows.indexed) {
      for (var x = 0, end = 0; x < row.length; x = end) {
        while (end < row.length && row[end] == row[x]) {
          end++;
        }
        canvas.drawRect(
          Rect.fromLTRB(x * w, y * h, end * w, (y + 1) * h),
          paint..color = _colors[row[x]]!,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant FeaturedCoverPainter old) => old.id != id;
}

class _PixelCoverPainter extends CustomPainter {
  _PixelCoverPainter(this.name, this.accent, {this.blank = false});
  final String name;

  /// Only the background, while the real cover is on its way.
  final bool blank;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(OrbitColors.glow, accent, 0.35)!,
            const Color(0xFF16102E),
          ],
        ).createShader(rect),
    );
    if (blank) return;
    var seed = name.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff);
    bool bit() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return (seed >> 16) & 3 != 0;
    }

    const r = 4;
    final cell = size.width * 0.46 / (2 * r + 1);
    final c = Offset(size.width / 2, size.height / 2);
    final on = <(int, int)>{};
    for (var dx = 0; dx <= r; dx++) {
      for (var dy = 0; dy <= dx; dy++) {
        if (dx + dy > r + 1 || !bit()) continue;
        for (final (a, b) in [(dx, dy), (dy, dx)]) {
          for (final sx in [1, -1]) {
            for (final sy in [1, -1]) {
              on.add((a * sx, b * sy));
            }
          }
        }
      }
    }
    on.add((0, 0));
    final face = Paint()..color = CupertinoColors.white;
    final rim = Paint()
      ..color = Color.lerp(CupertinoColors.white, accent, 0.55)!;
    for (final (x, y) in on) {
      final rect = Rect.fromLTWH(
        c.dx + (x - 0.5) * cell,
        c.dy + (y - 0.5) * cell,
        cell + 0.4,
        cell + 0.4,
      );
      final edge =
          !on.contains((x + 1, y)) ||
          !on.contains((x - 1, y)) ||
          !on.contains((x, y + 1)) ||
          !on.contains((x, y - 1));
      canvas.drawRect(rect, edge ? rim : face);
    }

    final ring = Paint()..color = accent.withValues(alpha: 0.9);
    final radius = size.width * 0.38;
    const dots = 28;
    for (var i = 0; i < dots; i++) {
      if (i % 4 == 3) continue;
      final a = i / dots * 2 * math.pi;
      final p = c + Offset(math.cos(a), math.sin(a) * 0.42) * radius;
      canvas.drawRect(
        Rect.fromCenter(center: p, width: cell * 0.7, height: cell * 0.7),
        ring,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PixelCoverPainter old) =>
      old.name != name || old.accent != accent || old.blank != blank;
}

class QuickTap extends StatefulWidget {
  const QuickTap({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<QuickTap> createState() => _QuickTapState();
}

class _QuickTapState extends State<QuickTap> {
  static const _maxDuration = Duration(milliseconds: 350);
  static const _maxTravel = 10.0;

  int? _pointer;
  Offset _start = Offset.zero;
  // Event time, not the clock: a busy moment must not turn a tap into a hold.
  Duration _downAt = Duration.zero;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _start = e.position;
        _downAt = e.timeStamp;
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer &&
            (e.position - _start).distance > _maxTravel) {
          _pointer = null;
        }
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) _pointer = null;
      },
      onPointerUp: (e) {
        if (e.pointer != _pointer) return;
        _pointer = null;
        if (e.timeStamp - _downAt <= _maxDuration) widget.onTap();
      },
      child: widget.child,
    );
  }
}

class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.game, this.menu = true});
  final Game game;

  final bool menu;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final preview = game.previewStateId == null
        ? null
        : store.states.where((s) => s.id == game.previewStateId).firstOrNull;
    final thumb = preview == null ? null : store.stateThumb(preview);
    final showPreview =
        store.settings.contextPreviews && thumb != null && thumb.existsSync();

    final tile = QuickTap(
      onTap: () => openGame(context, game),
      child: Semantics(
        button: true,
        onTap: () => openGame(context, game),
        label:
            '${game.name}, ${game.system.shortName}${game.favorite ? ', favorite' : ''}',
        excludeSemantics: true,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: GameCover(game: game, radius: 10),
            ),
            const SizedBox(height: 6),
            Text(
              game.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: OrbitColors.textDim),
            ),
          ],
        ),
      ),
    );
    if (!menu) return tile;
    return AdaptiveContextMenu(
      previewBuilder: (_) => SizedBox(
        width: 300,
        child: AspectRatio(
          aspectRatio: showPreview ? game.system.screenSize.aspectRatio : 1,
          child: showPreview
              ? Image.file(
                  thumb,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.none,
                )
              : GameCover(game: game, radius: 0),
        ),
      ),
      actions: gameMenuActions(context, store, game, preview: preview),
      child: tile,
    );
  }
}

Future<void> applyPatchTo(
  BuildContext context,
  OrbitStore store,
  Game g,
) async {
  final picked = await FilePicker.pickFiles();
  final path = picked.firstOrNull?.path;
  if (path == null || !context.mounted) return;
  final file = File(path);
  final patchName = file.uri.pathSegments.last;
  if (!Patcher.supports(patchName)) {
    await inform(context, 'Not a Patch', 'Pick an .ips or .bps file.');
    return;
  }
  final Uint8List patched;
  try {
    patched = Patcher.apply(
      await store.romFile(g).readAsBytes(),
      await file.readAsBytes(),
    );
  } on PatchException catch (e) {
    if (context.mounted) await inform(context, "Couldn't Patch", e.message);
    return;
  }
  if (!context.mounted) return;
  final base = patchName.substring(0, patchName.lastIndexOf('.'));
  final name = await promptText(
    context,
    'Patched Game',
    initial: '${g.name} ($base)',
    action: 'Add',
    message: patchName.toLowerCase().endsWith('.ips')
        ? 'IPS patches can’t check the game version. If it misbehaves, '
              'use the version the patch was made for.'
        : null,
  );
  if (name == null || name.trim().isEmpty) return;
  await store.addPatchedGame(g, patched, name.trim());
}

Future<void> importSaveInto(
  BuildContext context,
  OrbitStore store,
  Game g,
  File file,
) async {
  final name = file.uri.pathSegments.last;
  final check = SaveTransfer.check(name, await file.readAsBytes(), g.system);
  if (!context.mounted) return;
  if (check.kind != SaveFileKind.inGame) {
    await inform(
      context,
      check.kind == SaveFileKind.state ? 'Save State' : 'Not a Save File',
      check.note ?? '',
    );
    return;
  }
  final ok = await confirm(
    context,
    'Use This Save?',
    'In-game save “$name” replaces the one for ${g.name}. The current one is '
        'kept as a backup.${check.note == null ? '' : ' ${check.note}'}',
    action: 'Use Save',
  );
  if (!ok) return;
  await store.importSave(g, check.data!);
}

List<AdaptiveContextMenuAction> gameMenuActions(
  BuildContext context,
  OrbitStore store,
  Game g, {
  SaveState? preview,
}) {
  final native = PlatformInfo.isIOS26OrHigher();
  dynamic icon(String symbol, IconData fallback) => native ? symbol : fallback;
  return [
    if (preview != null)
      AdaptiveContextMenuAction(
        title: 'Resume from Preview',
        icon: icon('play.fill', CupertinoIcons.play_fill),
        onPressed: () => openGame(context, g, stateId: preview.id),
      ),
    if (OrbitWindows.instance.supported)
      AdaptiveContextMenuAction(
        title: 'Open in New Window',
        icon: icon('macwindow.badge.plus', CupertinoIcons.plus_rectangle),
        onPressed: () async {
          // The new window needs the core that covers are made with.
          await CoverMaker.instance.hold();
          await OrbitWindows.instance.open(g);
          Timer(const Duration(seconds: 4), CoverMaker.instance.release);
        },
      ),
    AdaptiveContextMenuAction(
      title: g.favorite ? 'Unfavorite' : 'Favorite',
      icon: icon(g.favorite ? 'star.slash' : 'star', CupertinoIcons.star),
      onPressed: () {
        g.favorite = !g.favorite;
        store.save();
      },
    ),
    AdaptiveContextMenuAction(
      title: 'Rename',
      icon: icon('pencil', CupertinoIcons.pencil),
      onPressed: () async {
        final name = await promptText(context, 'Rename Game', initial: g.name);
        if (name != null && name.trim().isNotEmpty) {
          g.name = name.trim();
          await store.save();
        }
      },
    ),
    AdaptiveContextMenuAction(
      title: 'Change Artwork',
      icon: icon('photo', CupertinoIcons.photo),
      onPressed: () => pickArtwork(context, store, g),
    ),
    AdaptiveContextMenuAction(
      title: 'Share',
      icon: icon('square.and.arrow.up', CupertinoIcons.share),
      onPressed: () => SharePlus.instance.share(
        ShareParams(files: [XFile(store.romFile(g).path)], subject: g.name),
      ),
    ),
    AdaptiveContextMenuAction(
      title: 'Copy Play Link',
      icon: icon('link', CupertinoIcons.link),
      onPressed: () =>
          Clipboard.setData(ClipboardData(text: 'retrova:///play/${g.id}')),
    ),
    AdaptiveContextMenuAction(
      title: 'Game Settings',
      icon: icon('slider.horizontal.3', CupertinoIcons.slider_horizontal_3),
      onPressed: () => showOrbitSheet<void>(
        context: context,
        useNestedNavigation: true,
        scrollableBuilder: (_, _) => GameSettingsScreen(game: g),
      ),
    ),
    AdaptiveContextMenuAction(
      title: 'Save States',
      icon: icon('square.stack.3d.up', CupertinoIcons.square_stack_3d_up),
      onPressed: () => Navigator.of(context).push(
        CupertinoPageRoute(
          builder: (_) => SaveStatesScreen(game: g, mode: StatesMode.browse),
        ),
      ),
    ),
    AdaptiveContextMenuAction(
      title: 'Apply Patch',
      icon: icon('bandage', CupertinoIcons.wand_stars),
      onPressed: () => applyPatchTo(context, store, g),
    ),
    AdaptiveContextMenuAction(
      title: 'Export Save File',
      icon: icon('arrow.up.doc', CupertinoIcons.doc_on_doc),
      onPressed: () async {
        final f = store.saveFile(g);
        if (await f.exists()) {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(f.path)], subject: '${g.name}.sav'),
          );
        } else if (context.mounted) {
          await inform(
            context,
            'No Save File',
            'Play the game and save in-game first.',
          );
        }
      },
    ),
    AdaptiveContextMenuAction(
      title: 'Import Save File',
      icon: icon('arrow.down.doc', CupertinoIcons.arrow_down_doc),
      onPressed: () async {
        final picked = await FilePicker.pickFiles();
        final path = picked.firstOrNull?.path;
        if (path == null || !context.mounted) return;
        await importSaveInto(context, store, g, File(path));
      },
    ),
    AdaptiveContextMenuAction(
      title: 'Delete',
      icon: icon('trash', Icons.delete_outline),
      isDestructive: true,
      onPressed: () async {
        final ok = await confirm(
          context,
          'Delete “${g.name}”?',
          'Its save file, save states and cheats will be deleted too.',
          action: 'Delete',
          destructive: true,
        );
        if (ok) await store.deleteGame(g);
      },
    ),
  ];
}
