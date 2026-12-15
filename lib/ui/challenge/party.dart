import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../challenge/challenge.dart';
import '../../challenge/play_now.dart';
import '../../data/store.dart';
import '../../platform/game_center.dart';
import '../game/game_screen.dart';
import '../library/game_tiles.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';
import '../widgets/orbit_sheet.dart';
import 'results_sheet.dart' show PlayerColors, RunChart;

Future<void> openParty(BuildContext context) => showOrbitSheet<void>(
  context: context,
  scrollableBuilder: (_, controller) => PartyScreen(controller: controller),
);

/// Up to eight people take turns on one device. Everybody gets the same run.
class PartyScreen extends StatefulWidget {
  const PartyScreen({super.key, this.controller});
  final ScrollController? controller;

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  static const _most = 8;

  late final _store = StoreScope.read(context);
  late final List<String> _names = [
    ..._store.settings.partyPlayers.take(_most),
    if (_store.settings.partyPlayers.length < 2) ...[
      if (_store.settings.partyPlayers.isEmpty)
        _store.settings.playerName.isEmpty
            ? 'Player 1'
            : _store.settings.playerName,
      'Player 2',
    ],
  ];
  List<FeaturedGame> _games = const [];
  int _game = 0;

  /// Null while the party is put together.
  List<FinishedRun?>? _runs;
  int _seed = 0;

  FeaturedGame get _featured => _games[_game];

  int get _next => _runs?.indexWhere((r) => r == null) ?? -1;

  @override
  void initState() {
    super.initState();
    FeaturedGame.catalog().then((g) {
      if (mounted) setState(() => _games = g);
    });
  }

  Future<void> _rename(int i) async {
    final picked = await promptText(
      context,
      'Name',
      hint: _names[i],
      action: 'Done',
    );
    final name = picked?.trim() ?? '';
    if (name.isEmpty || !mounted) return;
    setState(() => _names[i] = name.substring(0, math.min(16, name.length)));
  }

  void _start() {
    _store.settings.partyPlayers = [..._names];
    _store.save();
    setState(() {
      _seed = 1 + math.Random().nextInt(255);
      _runs = List.filled(_names.length, null);
    });
  }

  Future<void> _play() async {
    final i = _next, runs = _runs!;
    final lead = _ranking().firstOrNull;
    final run = await playPartyTurn(
      context,
      _featured,
      PartyTurn(
        seed: _seed,
        leader: lead == null ? null : _names[lead],
        leading: lead == null ? null : runs[lead]!.trace,
      ),
    );
    if (run == null || !mounted) return;
    setState(() => runs[i] = run);
    if (_next < 0) await GameCenter.instance.achieve('party');
  }

  /// Players who had their turn, the best one first.
  List<int> _ranking() {
    final runs = _runs ?? const [];
    return [
      for (var i = 0; i < runs.length; i++)
        if (runs[i] != null) i,
    ]..sort((a, b) {
      final d = runs[b]!.score - runs[a]!.score;
      return d != 0 ? d : a - b;
    });
  }

  int _place(int i) =>
      1 + _runs!.where((r) => r != null && r.score > _runs![i]!.score).length;

  Future<void> _share() async {
    final lines = [
      for (final i in _ranking())
        '${_place(i)}. ${_names[i]}  ${groupDigits(_runs![i]!.score)}',
    ];
    final best = _ranking().first;
    final c = Challenge(
      game: _featured.index,
      score: _runs![best]!.score,
      seconds: _featured.seconds,
      seed: _seed,
      from: _names[best],
      ghost: _runs![best]!.trace,
    );
    await SharePlus.instance.share(
      ShareParams(
        text:
            '${_featured.challenge} on Retrova\n${lines.join('\n')}\n\n'
            'Can you beat ${_names[best]}?\n${c.link}\n'
            'Or enter code ${c.code} in Retrova.',
      ),
    );
  }

  Future<void> _close() async {
    final runs = _runs;
    if (runs != null && _next >= 0 && runs.any((r) => r != null)) {
      if (!await confirm(
        context,
        'End the Party?',
        'The scores so far are not kept.',
        action: 'End Party',
        destructive: true,
      )) {
        return;
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final runs = _runs;
    final children = _games.isEmpty
        ? const <Widget>[]
        : runs == null
        ? _setup()
        : _next >= 0
        ? _turn()
        : _results();
    return PopScope(
      canPop: runs == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.black,
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            controller: widget.controller,
            padding: EdgeInsets.fromLTRB(
              math.max(20.0, (box.maxWidth - 560) / 2),
              18,
              math.max(20.0, (box.maxWidth - 560) / 2),
              60,
            ),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Party',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: CupertinoColors.white,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Close',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: const SizedBox.square(
                        dimension: 44,
                        child: Icon(
                          CupertinoIcons.xmark_circle_fill,
                          size: 30,
                          color: Color(0x66EBEBF5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              TouchPause(
                key: ValueKey(runs?.where((r) => r != null).length ?? 0),
                active: runs?.any((r) => r != null) ?? false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _label = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: CupertinoColors.white,
  );

  List<Widget> _setup() => [
    const Text(
      'One device, up to eight players. Everyone gets the same run, the '
      'best score wins.',
      style: TextStyle(fontSize: 16, height: 1.35, color: OrbitColors.textDim),
    ),
    const SizedBox(height: 24),
    const Text('Game', style: _label),
    const SizedBox(height: 12),
    Row(
      children: [
        for (final (i, f) in _games.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              button: true,
              selected: i == _game,
              label: f.challenge,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => setState(() => _game = i),
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(
                          color: i == _game
                              ? OrbitColors.glow
                              : const Color(0x00000000),
                          width: 3,
                        ),
                      ),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: FeaturedCover(f, radius: 13),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      f.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: i == _game
                            ? CupertinoColors.white
                            : OrbitColors.textDim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 28),
    Row(
      children: [
        const Expanded(child: Text('Players', style: _label)),
        Text(
          '${_names.length} of $_most',
          style: const TextStyle(fontSize: 15, color: OrbitColors.textDim),
        ),
      ],
    ),
    const SizedBox(height: 10),
    for (var i = 0; i < _names.length; i++)
      _PlayerRow(
        key: ValueKey('player $i'),
        index: i,
        name: _names[i],
        onTap: () => _rename(i),
        trailing: _names.length > 2
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _names.removeAt(i)),
                child: Semantics(
                  button: true,
                  label: 'Remove ${_names[i]}',
                  child: const SizedBox.square(
                    dimension: 44,
                    child: Icon(
                      CupertinoIcons.minus_circle_fill,
                      size: 22,
                      color: Color(0x80EBEBF5),
                    ),
                  ),
                ),
              )
            : null,
      ),
    if (_names.length < _most)
      CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 14),
        onPressed: () =>
            setState(() => _names.add('Player ${_names.length + 1}')),
        child: const Row(
          children: [
            SizedBox(width: 7),
            Icon(CupertinoIcons.add, size: 20, color: OrbitColors.glow),
            SizedBox(width: 19),
            Text(
              'Add Player',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: OrbitColors.glow,
              ),
            ),
          ],
        ),
      ),
    const SizedBox(height: 18),
    BigButton(label: 'Start the Party', onTap: _start),
  ];

  List<Widget> _turn() {
    final i = _next;
    final ranking = _ranking();
    return [
      const SizedBox(height: 18),
      Center(
        child: SizedBox(
          width: 120,
          height: 120,
          child: FeaturedCover(_featured, radius: 22),
        ),
      ),
      const SizedBox(height: 20),
      Text(
        ranking.isEmpty ? 'First up' : 'Pass it on to',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, color: OrbitColors.textDim),
      ),
      const SizedBox(height: 2),
      Text(
        _names[i],
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: PlayerColors.of(i),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        _featured.rules,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: OrbitColors.textDim),
      ),
      const SizedBox(height: 24),
      BigButton(label: 'I Am Ready', onTap: _play),
      if (ranking.isNotEmpty) ...[
        const SizedBox(height: 32),
        const Text('So far', style: _label),
        const SizedBox(height: 8),
        _board(ranking),
      ],
    ];
  }

  Widget _board(List<int> ranking) => Column(
    children: [
      for (final i in ranking)
        _PlayerRow(
          index: i,
          name: _names[i],
          place: _place(i),
          trailing: Text(
            groupDigits(_runs![i]!.score),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.white,
            ),
          ),
        ),
    ],
  );

  List<Widget> _results() {
    final ranking = _ranking();
    final winners = [
      for (final i in ranking)
        if (_place(i) == 1) i,
    ];
    final second = ranking.length > 1 ? ranking[1] : null;
    return [
      const SizedBox(height: 22),
      Text(
        winners.length > 1 ? 'A Tie!' : '${_names[winners.first]} Wins!',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: winners.length > 1
              ? CupertinoColors.white
              : PlayerColors.of(winners.first),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        winners.length > 1
            ? winners.map((i) => _names[i]).join(' and ')
            : _featured.challenge,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, color: OrbitColors.textDim),
      ),
      if (second != null) ...[
        const SizedBox(height: 22),
        Center(
          child: RunChart(
            mine: _runs![ranking.first]!.trace,
            myName: _names[ranking.first],
            myColor: PlayerColors.of(ranking.first),
            ghost: _runs![second]!.trace,
            ghostName: _names[second],
            ghostColor: PlayerColors.of(second),
            seconds: _featured.seconds,
          ),
        ),
      ],
      const SizedBox(height: 22),
      _board(ranking),
      const SizedBox(height: 22),
      BigButton(label: 'Play Again', onTap: _start),
      const SizedBox(height: 6),
      CupertinoButton(
        onPressed: _share,
        child: const Text(
          'Share Results',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: OrbitColors.glow,
          ),
        ),
      ),
      CupertinoButton(
        onPressed: () => setState(() => _runs = null),
        child: const Text(
          'Change Players or Game',
          style: TextStyle(fontSize: 17, color: CupertinoColors.white),
        ),
      ),
    ];
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    super.key,
    required this.index,
    required this.name,
    this.place,
    this.onTap,
    this.trailing,
  });
  final int index;
  final String name;
  final int? place;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Kit.hair, width: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: PlayerColors.of(index),
            ),
            child: Text(
              place != null
                  ? '$place'
                  : name.startsWith('Player ')
                  ? name.substring(7).characters.take(2).toString()
                  : name.characters.first.toUpperCase(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0B0B14),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: CupertinoColors.white,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: const EdgeInsets.symmetric(vertical: 16),
    color: OrbitColors.glow,
    borderRadius: BorderRadius.circular(18),
    onPressed: onTap,
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: CupertinoColors.white,
      ),
    ),
  );
}
