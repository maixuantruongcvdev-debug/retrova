import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../challenge/challenge.dart';
import '../../challenge/ghost.dart';
import '../../challenge/result_card.dart';
import '../../clips/clip_exporter.dart';
import '../../data/store.dart';
import '../../platform/photos.dart';
import '../game/game_screen.dart' show FinishedRun;
import '../game/pause_menu.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';

Future<String?> playerName(BuildContext context) async {
  final store = StoreScope.read(context);
  if (store.settings.playerName.isNotEmpty) return store.settings.playerName;
  final name = (await promptText(
    context,
    'Your Name',
    hint: 'Name',
    action: 'Done',
    message: 'Friends see it on your challenges.',
  ))?.trim();
  if (name == null || name.isEmpty) return null;
  store.settings.playerName = name.substring(0, name.length.clamp(0, 24));
  await store.save();
  return store.settings.playerName;
}

String challengeMessage(Challenge c, String challengeName) =>
    '${c.from ?? 'I'} scored ${groupDigits(c.score)} in $challengeName on '
    'Retrova. Can you beat it?\n${c.link}\nOr enter code ${c.code} in Retrova.';

Future<Challenge?> askChallengeCode(BuildContext context) async {
  final text = await promptText(
    context,
    'Challenge Code',
    hint: 'XXXXX-XXXXX',
    action: 'Play',
  );
  if (text == null || text.trim().isEmpty || !context.mounted) return null;
  final link = Uri.tryParse(text.trim());
  final c =
      (link == null ? null : Challenge.fromLink(link)) ??
      Challenge.fromCode(text);
  if (c == null) {
    await inform(context, 'Not a Challenge Code', 'Check it and try again.');
    return null;
  }
  return c;
}

Future<({Challenge? target})?> showChallengeIntro(
  BuildContext context, {
  required FeaturedGame featured,
  Challenge? target,
  BestRun? best,
}) => Navigator.of(context).push<({Challenge? target})>(
  glassRoute((_) => _Intro(featured: featured, target: target, best: best)),
);

class _Intro extends StatefulWidget {
  const _Intro({required this.featured, this.target, this.best});
  final BestRun? best;
  final FeaturedGame featured;
  final Challenge? target;

  @override
  State<_Intro> createState() => _IntroState();
}

class _IntroState extends State<_Intro> {
  late Challenge? _target = widget.target;

  Future<void> _code() async {
    final c = await askChallengeCode(context);
    if (c == null || !mounted) return;
    if (c.game != widget.featured.index) {
      await inform(
        context,
        'Another Game',
        'This challenge is for a game this version of Retrova doesn\'t have.',
      );
      return;
    }
    setState(() => _target = c);
  }

  @override
  Widget build(BuildContext context) {
    final featured = widget.featured;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 16),
        child: Column(
          children: [
            const Spacer(),
            Text(
              featured.challenge.toUpperCase(),
              style: const TextStyle(
                fontSize: 13,
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
                color: OrbitColors.textDim,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _target?.headline ?? '${featured.seconds} seconds',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: OrbitColors.text,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              featured.rules,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: OrbitColors.textDim),
            ),
            if (_target?.ghost != null ||
                _target == null && widget.best != null)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      CupertinoIcons.person_2_fill,
                      size: 18,
                      color: OrbitColors.ghost,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _target == null
                            ? 'Your best run, '
                                  '${groupDigits(widget.best!.score)}, '
                                  'plays along'
                            : "${_target!.from ?? 'Your friend'}'s score "
                                  'plays along, second by second',
                        style: const TextStyle(
                          fontSize: 15,
                          color: OrbitColors.ghost,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_target == null)
              CupertinoButton(
                onPressed: _code,
                child: const Text(
                  'Have a Code?',
                  style: TextStyle(fontSize: 15, color: OrbitColors.glow),
                ),
              ),
            const Spacer(),
            Row(
              children: [
                RoundControl(
                  symbol: 'house.fill',
                  fallback: CupertinoIcons.house_fill,
                  label: 'Library',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                RoundControl(
                  symbol: 'play.fill',
                  fallback: CupertinoIcons.play_fill,
                  label: 'Start',
                  tint: OrbitColors.glow,
                  onTap: () => Navigator.of(context).pop((target: _target)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showChallengeResults(
  BuildContext context, {
  required FeaturedGame featured,
  required FinishedRun run,
  Challenge? target,
  RunTrace? ghost,
  String ghostName = '',
  int? best,
  Future<void> Function()? clip,
}) async {
  final again = await Navigator.of(context).push<bool>(
    glassRoute(
      (_) => _Results(
        featured: featured,
        run: run,
        target: target,
        ghost: ghost,
        ghostName: ghostName,
        best: best,
        clip: clip,
      ),
    ),
  );
  return again ?? false;
}

class _Results extends StatefulWidget {
  const _Results({
    required this.featured,
    required this.run,
    this.target,
    this.ghost,
    this.ghostName = '',
    this.best,
    this.clip,
  });
  final FeaturedGame featured;
  final FinishedRun run;
  int get score => run.score;
  final Challenge? target;
  final RunTrace? ghost;
  final String ghostName;

  /// The best score before this run.
  final int? best;
  final Future<void> Function()? clip;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  String? _note;
  Timer? _noteTimer;

  void _say(String s) {
    _noteTimer?.cancel();
    setState(() => _note = s);
    _noteTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _note = null);
    });
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    super.dispose();
  }

  String? get _verdict {
    final t = widget.target;
    if (t == null) {
      final best = widget.best;
      if (widget.score == 0 || best == null) return null;
      return widget.score > best
          ? 'New best! It was ${groupDigits(best)}'
          : 'Your best is ${groupDigits(best)}';
    }
    final who = t.from ?? 'your friend';
    if (widget.score > t.score) return 'You beat $who!';
    if (widget.score == t.score) return 'A tie with $who';
    return '${t.from ?? 'Your friend'} wins by ${groupDigits(t.score - widget.score)}';
  }

  Future<Challenge?> _mine() async {
    final name = await playerName(context);
    if (name == null) return null;
    return Challenge(
      game: widget.featured.index,
      score: widget.score,
      seconds: widget.featured.seconds,
      seed: widget.run.seed,
      ghost: widget.run.trace,
      from: name,
    );
  }

  Future<void> _challenge() async {
    final c = await _mine();
    if (c == null) return;
    await SharePlus.instance.share(
      ShareParams(text: challengeMessage(c, widget.featured.challenge)),
    );
  }

  Future<void> _shareCard() async {
    final c = await _mine();
    if (c == null || !mounted) return;
    final png = await renderResultCard(
      challengeName: widget.featured.challenge,
      score: widget.score,
      challenge: c,
      picture: widget.run.picture,
      verdict: widget.target == null ? null : _verdict,
    );
    if (png == null || !mounted) return;
    final store = StoreScope.read(context);
    final f = File(
      '${store.exportsDir.path}/${widget.featured.title}-result.png',
    );
    await f.writeAsBytes(png);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(f.path, mimeType: 'image/png')],
        text: challengeMessage(c, widget.featured.challenge),
      ),
    );
  }

  Future<void> _copy() async {
    final c = await _mine();
    if (c == null) return;
    await Clipboard.setData(ClipboardData(text: '${c.link}'));
    _say('Link Copied · Code ${c.code}');
  }

  @override
  Widget build(BuildContext context) {
    void pop(bool again) => Navigator.of(context).pop(again);
    final verdict = _verdict;
    return TouchPause(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            children: [
              const Spacer(),
              Text(
                widget.featured.challenge.toUpperCase(),
                style: const TextStyle(
                  fontSize: 13,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.textDim,
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                label: 'Score ${widget.score}',
                excludeSemantics: true,
                child: Text(
                  groupDigits(widget.score),
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w800,
                    color: OrbitColors.text,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                verdict ?? '${widget.featured.seconds} seconds',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color:
                      verdict != null &&
                          widget.score >
                              (widget.target?.score ?? widget.best ?? 0)
                      ? OrbitColors.glow
                      : OrbitColors.textDim,
                ),
              ),
              if (!widget.run.trace.isEmpty) ...[
                const SizedBox(height: 16),
                RunChart(
                  mine: widget.run.trace,
                  ghost: widget.ghost,
                  ghostName: widget.ghostName,
                  seconds: widget.featured.seconds,
                ),
              ],
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  spacing: 10,
                  children: [
                    PauseTile(
                      'person.2.fill',
                      'Challenge a Friend',
                      onTap: _challenge,
                    ),
                    PauseTile(
                      'square.and.arrow.up',
                      'Share Result',
                      onTap: _shareCard,
                    ),
                    PauseTile('link', 'Copy Challenge Link', onTap: _copy),
                    if (widget.clip != null)
                      PauseTile(
                        'play.rectangle.on.rectangle',
                        'Last 15 Seconds',
                        onTap: widget.clip!,
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: 36,
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _note == null ? 0 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: Text(
                      _note ?? '',
                      style: const TextStyle(
                        fontSize: 14,
                        color: OrbitColors.textDim,
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  RoundControl(
                    symbol: 'house.fill',
                    fallback: CupertinoIcons.house_fill,
                    label: 'Library',
                    onTap: () => pop(false),
                  ),
                  const Spacer(),
                  RoundControl(
                    symbol: 'arrow.counterclockwise',
                    fallback: CupertinoIcons.arrow_counterclockwise,
                    label: 'Play Again',
                    tint: OrbitColors.glow,
                    onTap: () => pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One for each player of a party.
abstract final class PlayerColors {
  static const _all = [
    Color(0xFFB896FF),
    Color(0xFF7FD8FF),
    Color(0xFFFFC83D),
    Color(0xFF5BE38D),
    Color(0xFFFF8AD8),
    Color(0xFFFF9A5C),
    Color(0xFFD6E05A),
    Color(0xFFE4E4F4),
  ];
  static Color of(int i) => _all[i % _all.length];
}

/// Both scores over the length of the run.
class RunChart extends StatelessWidget {
  const RunChart({
    super.key,
    required this.mine,
    this.ghost,
    this.ghostName = '',
    this.myName = 'You',
    this.myColor = OrbitColors.glow,
    this.ghostColor = OrbitColors.ghost,
    required this.seconds,
  });
  final RunTrace mine;
  final RunTrace? ghost;
  final String ghostName, myName;
  final Color myColor, ghostColor;
  final int seconds;

  @override
  Widget build(BuildContext context) => Semantics(
    label: ghost == null
        ? 'How your score went'
        : 'How your score and that of $ghostName went',
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        children: [
          SizedBox(
            height: 92,
            width: double.infinity,
            child: CustomPaint(
              painter: _RunPainter(
                mine,
                ghost,
                seconds * 60,
                myColor,
                ghostColor,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(child: _key(myName, myColor)),
                    if (ghost != null) ...[
                      const SizedBox(width: 16),
                      Flexible(child: _key(ghostName, ghostColor)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$seconds s',
                style: const TextStyle(
                  fontSize: 12,
                  color: OrbitColors.textDim,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _key(String name, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: OrbitColors.textDim),
        ),
      ),
    ],
  );
}

class _RunPainter extends CustomPainter {
  _RunPainter(
    this.mine,
    this.ghost,
    this.frames,
    this.myColor,
    this.ghostColor,
  );
  final Color myColor, ghostColor;
  final RunTrace mine;
  final RunTrace? ghost;
  final int frames;

  @override
  void paint(Canvas canvas, Size size) {
    var top = 10;
    for (final t in [mine, ?ghost]) {
      for (final (_, s) in t.steps) {
        if (s > top) top = s;
      }
    }
    Offset at(int f, int s) => Offset(
      (f / frames).clamp(0, 1) * size.width,
      size.height - 2 - s / top * (size.height - 6),
    );
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      Paint()..color = const Color(0x33FFFFFF),
    );
    void line(RunTrace t, Color color, double width) {
      final path = Path()..moveTo(0, at(0, 0).dy);
      var last = 0;
      for (final (f, s) in t.steps) {
        path
          ..lineTo(at(f, last).dx, at(f, last).dy)
          ..lineTo(at(f, s).dx, at(f, s).dy);
        last = s;
      }
      path.lineTo(size.width, at(0, last).dy);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );
    }

    if (ghost != null) line(ghost!, ghostColor, 2);
    line(mine, myColor, 2.5);
  }

  @override
  bool shouldRepaint(_RunPainter old) => old.mine != mine || old.ghost != ghost;
}

Future<void> showClipReady(
  BuildContext context, {
  required String path,
  Challenge? challenge,
  String? album,
}) async {
  while (true) {
    if (!context.mounted) return;
    final picked = await showActionSheet(
      context,
      title: 'Last 15 Seconds',
      actions: [
        const SheetAction('preview', 'Preview'),
        const SheetAction('photos', 'Save to Photos'),
        const SheetAction('share', 'Share'),
        if (challenge != null) const SheetAction('link', 'Copy Challenge Link'),
      ],
    );
    switch (picked) {
      case 'preview':
        await ClipExporter.preview(path);
      case 'photos':
        final ok = await savePhoto(path, album: album);
        if (context.mounted && !ok) {
          await inform(context, 'No Access to Photos', 'Use Share instead.');
        }
        if (ok) return;
      case 'share':
        await SharePlus.instance.share(
          ShareParams(files: [XFile(path, mimeType: 'video/mp4')]),
        );
        return;
      case 'link':
        await Clipboard.setData(ClipboardData(text: '${challenge!.link}'));
        return;
      default:
        return;
    }
  }
}

Route<void> showProgressOverlay(
  BuildContext context,
  String title,
  ValueListenable<double> progress,
) {
  final route = glassRoute<void>(
    (_) => PopScope(
      canPop: false,
      child: Center(
        child: SizedBox(
          width: 220,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.text,
                ),
              ),
              const SizedBox(height: 14),
              ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (_, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: ColoredBox(color: Color(0x33FFFFFF)),
                        ),
                        Positioned.fill(
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: v.clamp(0, 1),
                            child: const ColoredBox(color: OrbitColors.glow),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  unawaited(Navigator.of(context).push(route));
  return route;
}
