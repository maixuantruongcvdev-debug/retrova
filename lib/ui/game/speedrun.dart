import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../data/speedrun.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';
import 'pause_menu.dart';

enum SpeedrunChoice { reset, here, stop }

/// The clock over the game. A tap ends the current part.
class SpeedrunBar extends StatelessWidget {
  const SpeedrunBar({
    super.key,
    required this.run,
    required this.frame,
    required this.onSplit,
  });
  final SpeedrunRun run;

  /// Changes with every picture, and so does the clock.
  final Listenable frame;
  final VoidCallback onSplit;

  @override
  Widget build(BuildContext context) {
    final behind = run.behind;
    const numbers = [ui.FontFeature.tabularFigures()];
    return Semantics(
      button: true,
      label: run.done ? 'Run over' : 'Split, ${run.current}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: run.done ? null : onSplit,
        child: Glass(
          blur: false,
          radius: 18,
          padding: const EdgeInsets.fromLTRB(14, 3, 5, 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      run.done
                          ? run.record
                                ? 'New best run'
                                : run.practice != null
                                ? 'Practice run'
                                : 'Finished'
                          : run.plan.splits.length == 1
                          ? 'Speedrun'
                          : '${run.current} · '
                                '${(run.times.length + 1).clamp(1, run.plan.splits.length)}'
                                '/${run.plan.splits.length}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: run.record
                            ? const Color(0xFFFFC83D)
                            : OrbitColors.textDim,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: frame,
                    builder: (_, _) => Text(
                      runTime(run.elapsed),
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: OrbitColors.text,
                        fontFeatures: numbers,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
              if (behind != null) ...[
                const SizedBox(width: 12),
                Text(
                  runDelta(behind),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: run.goldSplit
                        ? const Color(0xFFFFC83D)
                        : behind <= 0
                        ? const Color(0xFF2BE36B)
                        : const Color(0xFFFF6B61),
                    fontFeatures: numbers,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
              const SizedBox(width: 12),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: run.done ? const Color(0x33FFFFFF) : OrbitColors.glow,
                ),
                child: Icon(
                  run.done
                      ? CupertinoIcons.checkmark_alt
                      : CupertinoIcons.flag_fill,
                  size: 15,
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

Future<SpeedrunChoice?> showSpeedrun(
  BuildContext context,
  Game game, {
  SpeedrunRun? run,
}) => Navigator.of(
  context,
).push<SpeedrunChoice>(glassRoute((_) => _SpeedrunSheet(game: game, run: run)));

class _SpeedrunSheet extends StatefulWidget {
  const _SpeedrunSheet({required this.game, this.run});
  final Game game;
  final SpeedrunRun? run;

  @override
  State<_SpeedrunSheet> createState() => _SpeedrunSheetState();
}

class _SpeedrunSheetState extends State<_SpeedrunSheet> {
  late final _store = StoreScope.read(context);
  late final SpeedrunPlan _plan = _store.settings.speedruns.putIfAbsent(
    widget.game.id,
    SpeedrunPlan.new,
  );

  Future<bool> _mayChange() async =>
      _plan.best.isEmpty ||
      await confirm(
        context,
        'Change the Splits?',
        'Your best times belong to the splits you have now and will be '
            'cleared.',
        action: 'Change',
      );

  Future<void> _name([int? i]) async {
    // A new split comes before the last one, which ends the run.
    final text = (await promptText(
      context,
      i == null ? 'New Split' : 'Rename Split',
      hint: i == null ? 'First boss' : _plan.splits[i],
      action: 'Done',
    ))?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    final name = text.substring(0, text.length.clamp(0, 30));
    if (i != null) {
      setState(() => _plan.splits = [..._plan.splits]..[i] = name);
    } else {
      if (!await _mayChange() || !mounted) return;
      setState(
        () => _plan.setSplits(
          [..._plan.splits]..insert(_plan.splits.length - 1, name),
        ),
      );
    }
    await _store.save();
  }

  Future<void> _edit(int i) async {
    final picked = await showActionSheet(
      context,
      title: _plan.splits[i],
      actions: [
        const SheetAction('name', 'Rename'),
        if (_plan.splits.length > 1)
          const SheetAction('remove', 'Remove', destructive: true),
      ],
    );
    if (!mounted) return;
    if (picked == 'name') await _name(i);
    if (picked == 'remove') {
      if (!await _mayChange() || !mounted) return;
      setState(() => _plan.setSplits([..._plan.splits]..removeAt(i)));
      await _store.save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final record = _plan.record;
    void pop([SpeedrunChoice? c]) => Navigator.of(context).pop(c);
    const dim = TextStyle(fontSize: 15, color: OrbitColors.textDim);
    const numbers = TextStyle(
      fontSize: 16,
      color: OrbitColors.textDim,
      fontFeatures: [ui.FontFeature.tabularFigures()],
    );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      const SizedBox(height: 24),
                      const Text(
                        'Speedrun Timer',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: OrbitColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        run?.practice != null
                            ? '${run!.practice}, so this run is practice only.'
                            : record == null
                            ? 'Tap the clock at the end of each part. It '
                                  'counts game time, so pauses are free.'
                            : 'Best run ${runTime(record)} · '
                                  '${_plan.attempts} '
                                  '${_plan.attempts == 1 ? 'attempt' : 'attempts'}',
                        textAlign: TextAlign.center,
                        style: dim,
                      ),
                      const SizedBox(height: 22),
                      KitGroup(
                        children: [
                          for (final (i, name) in _plan.splits.indexed)
                            KitTile(
                              title: Text(name),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_plan.best.isNotEmpty)
                                    Text(
                                      runTime(_plan.best[i]),
                                      style: numbers,
                                    ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    CupertinoIcons.ellipsis,
                                    size: 16,
                                    color: OrbitColors.textDim,
                                  ),
                                ],
                              ),
                              onTap: () => _edit(i),
                            ),
                          if (_plan.splits.length < 30)
                            KitTile(
                              leading: const Icon(
                                CupertinoIcons.add,
                                size: 20,
                                color: OrbitColors.glow,
                              ),
                              title: const Text('Add Split'),
                              onTap: _name,
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            spacing: 10,
                            children: [
                              PauseTile(
                                'arrow.counterclockwise',
                                run == null
                                    ? 'Restart Game and Start'
                                    : 'Restart Game and Run',
                                onTap: () => pop(SpeedrunChoice.reset),
                              ),
                              if (run == null)
                                PauseTile(
                                  'timer',
                                  'Start From Here',
                                  onTap: () => pop(SpeedrunChoice.here),
                                )
                              else
                                PauseTile(
                                  'stop.fill',
                                  'Stop the Timer',
                                  onTap: () => pop(SpeedrunChoice.stop),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                RoundControl(
                  symbol: 'xmark',
                  fallback: CupertinoIcons.xmark,
                  label: 'Back to the Game',
                  onTap: pop,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
