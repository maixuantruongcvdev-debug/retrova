import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../data/journal.dart';
import '../../data/store.dart';
import '../library/game_tiles.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';
import '../widgets/orbit_sheet.dart';

Future<void> openJournal(BuildContext context) => showOrbitSheet<void>(
  context: context,
  scrollableBuilder: (_, controller) => JournalScreen(controller: controller),
);

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key, this.controller});
  final ScrollController? controller;

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _card = GlobalKey();

  Future<void> _share(OrbitStore store) async {
    final box = _card.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return;
    final image = await box.toImage(pixelRatio: 1080 / box.size.width);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return;
    final f = File('${store.exportsDir.path}/My week in Retrova.png');
    await f.writeAsBytes(png.buffer.asUint8List());
    await SharePlus.instance.share(
      ShareParams(files: [XFile(f.path, mimeType: 'image/png')]),
    );
  }

  Future<void> _clear(Journal journal) async {
    if (await confirm(
      context,
      'Clear the Journal?',
      'Every session and its picture is removed from this device. Your games '
          'and saves stay.',
      action: 'Clear',
      destructive: true,
    )) {
      await journal.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final journal = store.journal;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: LayoutBuilder(
        builder: (context, box) => ListenableBuilder(
          listenable: journal,
          builder: (context, _) {
            final all = journal.sessions;
            final week = journal.week(DateTime.now());
            final side = math.max(16.0, (box.maxWidth - 680) / 2);
            return ListView(
              controller: widget.controller,
              padding: EdgeInsets.fromLTRB(side, 18, side, 100),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Journal',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ),
                    const SheetCloseButton(),
                  ],
                ),
                const SizedBox(height: 18),
                if (all.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: KitEmpty(
                      symbol: 'book.closed.fill',
                      fallback: CupertinoIcons.book_fill,
                      title: 'Nothing Here Yet',
                      message:
                          'Play a game for a little while and the session '
                          'appears here, with the last picture.',
                    ),
                  )
                else ...[
                  RepaintBoundary(
                    key: _card,
                    child: _WeekCard(week: week, store: store),
                  ),
                  const SizedBox(height: 12),
                  if (week.total > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        onPressed: () => _share(store),
                        child: const Text(
                          'Share My Week',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: OrbitColors.glow,
                          ),
                        ),
                      ),
                    ),
                  for (final (i, s) in all.indexed) ...[
                    if (i == 0 || Kit.day(all[i - 1].start) != Kit.day(s.start))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                        child: Text(
                          Kit.day(s.start),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: CupertinoColors.white,
                          ),
                        ),
                      ),
                    _SessionRow(session: s, store: store),
                  ],
                ],
                const SizedBox(height: 26),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Keep a Journal',
                        style: TextStyle(
                          fontSize: 17,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ),
                    AdaptiveSwitch(
                      value: store.settings.journal,
                      activeColor: OrbitColors.glow,
                      onChanged: (v) {
                        store.settings.journal = v;
                        store.save();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'The journal stays on this device.',
                  style: TextStyle(fontSize: 14, color: OrbitColors.textDim),
                ),
                if (all.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      onPressed: () => _clear(journal),
                      child: const Text(
                        'Clear Journal',
                        style: TextStyle(
                          fontSize: 16,
                          color: OrbitColors.danger,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.week, required this.store});
  final Week week;
  final OrbitStore store;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final most = week.seconds.reduce(math.max);
    final first = week.games.firstOrNull;
    final top = first == null ? null : store.gameById(first.key);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1430),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Last 7 days',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB896FF),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      week.total == 0 ? 'No games' : playTime(week.total),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: CupertinoColors.white,
                      ),
                    ),
                    if (first != null)
                      Text(
                        'Most of it in ${week.names[first.key]}, '
                        '${playTime(first.value)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: OrbitColors.textDim,
                        ),
                      ),
                  ],
                ),
              ),
              if (top != null) ...[
                const SizedBox(width: 14),
                SizedBox(
                  width: 64,
                  height: 64,
                  child: GameCover(game: top, radius: 12),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Semantics(
                      label:
                          '${Kit.day(week.days[i])}, '
                          '${playTime(week.seconds[i])}',
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (week.seconds[i] == most && most > 0)
                            FittedBox(
                              child: Text(
                                playTime(most),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: CupertinoColors.white,
                                ),
                              ),
                            ),
                          const SizedBox(height: 3),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            height: most == 0
                                ? 3
                                : math.max(3, 54 * week.seconds[i] / most),
                            decoration: BoxDecoration(
                              color: week.seconds[i] == 0
                                  ? const Color(0x33FFFFFF)
                                  : OrbitColors.glow,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _letters[week.days[i].weekday - 1],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == 6
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: i == 6
                                  ? CupertinoColors.white
                                  : OrbitColors.textDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.store});
  final PlaySession session;
  final OrbitStore store;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final game = store.gameById(s.gameId);
    Future<void> menu() async {
      final picked = await showActionSheet(
        context,
        title: s.name,
        actions: [
          if (game != null) const SheetAction('play', 'Play'),
          const SheetAction('remove', 'Remove Session', destructive: true),
        ],
      );
      if (picked == 'remove') await store.journal.remove(s);
      if (picked == 'play' && game != null && context.mounted) {
        await openGame(context, game);
      }
    }

    Widget cover() => game == null
        ? const ColoredBox(color: Color(0xFF2A2A30))
        : GameCover(game: game, radius: 0);
    return Semantics(
      button: true,
      label: '${s.name}, ${Kit.clock(s.start)}, ${playTime(s.seconds)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: menu,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 96,
                  height: 72,
                  child: s.picture
                      ? Image.file(
                          store.journal.picture(s),
                          fit: BoxFit.cover,
                          cacheWidth: 400,
                          filterQuality: FilterQuality.none,
                          errorBuilder: (_, _, _) => cover(),
                        )
                      : cover(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Kit.clock(s.start)} · ${s.system.shortName}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: OrbitColors.textDim,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                playTime(s.seconds),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
