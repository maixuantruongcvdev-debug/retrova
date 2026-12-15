import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../app_info.dart';
import '../guide/guide_screen.dart';
import '../../challenge/challenge.dart';
import '../../challenge/play_now.dart';
import '../../data/journal.dart';
import '../../data/rating_moment.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../platform/app_store.dart';
import '../../platform/game_center.dart';
import '../challenge/party.dart';
import '../challenge/results_sheet.dart';
import '../game/game_screen.dart';
import '../journal/journal_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/skin_gallery.dart';
import '../welcome/update_screen.dart';
import '../widgets/dialogs.dart';
import '../widgets/motion.dart';
import '../widgets/orbit_kit.dart';
import 'game_tiles.dart';

const _dim = Color(0x99EBEBF5);

sealed class _Filter {
  const _Filter();
}

class _All extends _Filter {
  const _All();
}

class _Favorites extends _Filter {
  const _Favorites();
}

class _Recent extends _Filter {
  const _Recent();
}

class _System extends _Filter {
  const _System(this.system);
  final GameSystem system;
  @override
  bool operator ==(Object other) => other is _System && other.system == system;
  @override
  int get hashCode => system.hashCode;
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  int _tab = 0;
  bool _searching = false;
  String _query = '';
  _Filter _filter = const _All();

  DateTime _filterChangedAt = DateTime(0);

  bool _current = false;
  bool _updateSeen = false;

  @override
  void initState() {
    super.initState();
    AppStore.instance.update.addListener(_offerUpdate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current == _current) return;
    _current = current;
    if (!current) return;
    _offerUpdate();
    unawaited(_rate());
  }

  /// Only ever in front of the library, so a running game is left alone.
  void _offerUpdate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final release = AppStore.instance.update.value;
      if (release == null || !mounted || !_current) return;
      if (_updateSeen && !release.required) return;
      _updateSeen = true;
      Navigator.of(context).push(updateRoute(release));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// After a game, once the library has settled.
  Future<void> _rate() async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted || !_current) return;
    final played = GameScreenState.lastSession;
    GameScreenState.lastSession = Duration.zero;
    if (played < RatingMoment.minSession) return;
    final store = StoreScope.read(context);
    final ask =
        AppStore.instance.update.value == null &&
        store.settings.rating.ended(
          played,
          now: DateTime.now(),
          version: appVersion,
        );
    await store.save();
    if (ask) await AppStore.instance.askForRating();
  }

  @override
  void dispose() {
    AppStore.instance.update.removeListener(_offerUpdate);
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final store = StoreScope.read(context);
    final picked = await FilePicker.pickFiles();
    final files = [
      for (final f in picked)
        if (f.path != null) File(f.path!),
    ];
    if (files.isEmpty) return;
    final skipped = await store.importGames(files);
    if (!mounted) return;
    final saves = store.lastImportedSaves.length;
    final added = files.length - skipped.length - saves;
    final parts = [
      if (added > 0 || saves == 0) 'Added $added game${added == 1 ? '' : 's'}',
      if (saves > 0) '$saves save${saves == 1 ? '' : 's'} matched',
      if (skipped.isNotEmpty)
        '${skipped.length} file${skipped.length == 1 ? '' : 's'} skipped',
    ];
    AdaptiveSnackBar.show(
      context,
      message: parts.join(' · '),
      type: skipped.isEmpty
          ? AdaptiveSnackBarType.success
          : AdaptiveSnackBarType.warning,
    );
  }

  void _resume(OrbitStore store, Game game) {
    openGame(
      context,
      game,
      stateId: store.statesFor(game.id, kind: StateKind.auto).firstOrNull?.id,
    );
  }

  void _startSearch() {
    setState(() {
      _tab = 0;
      _searching = true;
    });
    _searchFocus.requestFocus();
  }

  void _endSearch() {
    _search.clear();
    _searchFocus.unfocus();
    setState(() {
      _searching = false;
      _query = '';
    });
  }

  List<Game> _games(OrbitStore store) {
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      return store.games
          .where(
            (g) =>
                g.name.toLowerCase().contains(q) ||
                g.system.fullName.toLowerCase().contains(q),
          )
          .toList();
    }
    return switch (_filter) {
      _All() => store.gamesSorted,
      _Favorites() => store.favorites,
      _Recent() => store.recentlyPlayed,
      _System(:final system) => store.gamesFor(system),
    };
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CupertinoPageScaffold(
      backgroundColor: OrbitColors.space,
      resizeToAvoidBottomInset: false,
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeIndexedStack(
              index: _tab,
              children: [
                _library(context),
                const _PlayTab(),
                const SkinsShop(),
              ],
            ),
          ),
          if (_searching)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              left: 16,
              right: 16,
              bottom: math.max(
                MediaQuery.viewInsetsOf(context).bottom + 10,
                bottom > 0 ? bottom - 2 : 16,
              ),
              child: _SearchBar(
                controller: _search,
                focus: _searchFocus,
                onChanged: (v) => setState(() {
                  _query = v.trim();
                  _filterChangedAt = DateTime.now();
                }),
                onClose: _endSearch,
              ),
            )
          else if (PlatformInfo.isIOS26OrHigher())
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Transform.translate(
                offset: const Offset(-6, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: 304,
                      child: IOS26NativeTabBar(
                        destinations: [
                          for (final t in _TabBar._tabs)
                            AdaptiveNavigationDestination(
                              icon: t.$2,
                              label: t.$1,
                            ),
                        ],
                        selectedIndex: _tab,
                        tint: OrbitColors.glow,
                        showNativeView:
                            ModalRoute.of(context)?.isCurrent ?? true,
                        onTap: (i) {
                          if (_searching) _endSearch();
                          setState(() => _tab = i);
                        },
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(-12, bottom > 0 ? 11 - bottom : -12),
                      child: Semantics(
                        button: true,
                        label: _searching ? 'Close Search' : 'Search',
                        child: SizedBox(
                          width: 59,
                          height: 59,
                          child: AdaptiveButton.sfSymbol(
                            useSmoothRectangleBorder: false,
                            onPressed: _searching ? _endSearch : _startSearch,
                            sfSymbol: SFSymbol(
                              _searching ? 'xmark' : 'magnifyingglass',
                              size: 20,
                              color: CupertinoColors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Positioned(
              left: 16,
              right: 16,
              bottom: bottom > 0 ? bottom - 6 : 16,
              child: _TabBar(
                tab: _tab,
                onTab: (i) {
                  if (_searching) _endSearch();
                  setState(() => _tab = i);
                },
                onSearch: _searching ? _endSearch : _startSearch,
                searching: _searching,
              ),
            ),
        ],
      ),
    );
  }

  Widget _library(BuildContext context) {
    final store = StoreScope.of(context);
    final columns = math.max(
      3,
      (MediaQuery.sizeOf(context).width - 32 + 14) ~/ (150 + 14),
    );
    if (store.games.isEmpty) {
      return SafeArea(
        child: _EmptyLibrary(
          onImport: _import,
          onPlayNow: () => playNow(context),
        ),
      );
    }
    final suspended = store.suspendedGameId == null
        ? null
        : store.gameById(store.suspendedGameId!);
    final last = suspended ?? store.recentlyPlayed.firstOrNull;
    final games = _games(store);
    final filters = <(_Filter, String)>[
      (const _All(), 'All Games'),
      if (store.favorites.isNotEmpty) (const _Favorites(), 'Favorites'),
      if (store.recentlyPlayed.isNotEmpty) (const _Recent(), 'Recently Played'),
      for (final s in store.systemsInLibrary) (_System(s), s.fullName),
    ];
    if (!filters.any((f) => f.$1 == _filter)) _filter = const _All();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: _searching
                    ? const Align(
                        key: ValueKey('search-title'),
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            'Search',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                              color: CupertinoColors.white,
                            ),
                          ),
                        ),
                      )
                    : Row(
                        key: const ValueKey('library-title'),
                        children: [
                          const Expanded(
                            child: Text(
                              'Library',
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: CupertinoColors.white,
                              ),
                            ),
                          ),
                          GlassIconButton(
                            symbol: 'plus',
                            fallback: CupertinoIcons.add,
                            label: 'Import Games',
                            onTap: _import,
                          ),
                          const SizedBox(width: 10),
                          GlassIconButton(
                            symbol: 'questionmark',
                            fallback: CupertinoIcons.question,
                            label: 'How to Use Retrova',
                            onTap: () => openGuide(context),
                          ),
                          const SizedBox(width: 10),
                          GlassIconButton(
                            symbol: 'gearshape',
                            fallback: CupertinoIcons.gear,
                            label: 'Settings',
                            onTap: () => openSettings(context),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Reveal(
              visible: !_searching,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _UpNext(
                    game: last,
                    suspended: suspended != null,
                    onResume: last == null
                        ? null
                        : () => suspended != null
                              ? _resume(store, suspended)
                              : openGame(context, last),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                    child: Row(
                      children: [
                        Flexible(
                          child: AdaptivePopupMenuButton.widget<int>(
                            items: [
                              for (var i = 0; i < filters.length; i++)
                                AdaptivePopupMenuItem<int>(
                                  label: filters[i].$2,
                                  value: i,
                                  selected: filters[i].$1 == _filter,
                                ),
                            ],
                            onSelected: (i, _) => setState(() {
                              _filter = filters[i].$1;
                              _filterChangedAt = DateTime.now();
                            }),
                            child: Semantics(
                              button: true,
                              label: 'Show',
                              value: filters
                                  .firstWhere((f) => f.$1 == _filter)
                                  .$2,
                              excludeSemantics: true,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: _Swap(
                                      filters
                                          .firstWhere((f) => f.$1 == _filter)
                                          .$2,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: CupertinoColors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    CupertinoIcons.chevron_down,
                                    size: 16,
                                    color: OrbitColors.glow,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _Swap(
                          games.length == 1
                              ? '1 game'
                              : '${games.length} games',
                          style: const TextStyle(fontSize: 15, color: _dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (games.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No Results',
                  style: TextStyle(color: OrbitColors.textDim, fontSize: 17),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                18,
                16,
                130 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.8,
                ),
                itemCount: games.length,
                findChildIndexCallback: (key) {
                  final id = (key as ValueKey<String>).value;
                  final i = games.indexWhere((g) => g.id == id);
                  return i < 0 ? null : i;
                },
                itemBuilder: (_, i) => _FlipTile(
                  key: ValueKey(games[i].id),
                  index: i,
                  columns: columns,
                  appear:
                      DateTime.now().difference(_filterChangedAt) <
                      const Duration(milliseconds: 700),
                  child: GameTile(game: games[i], menu: !_searching),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UpNext extends StatelessWidget {
  const _UpNext({this.game, this.suspended = false, this.onResume});
  final Game? game;
  final bool suspended;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FeaturedGame>>(
      future: FeaturedGame.catalog(),
      builder: (context, snap) {
        // Another one each day.
        final all = snap.data ?? const <FeaturedGame>[];
        final f = all.isEmpty
            ? null
            : all[DateTime.now().difference(DateTime(2026)).inDays %
                  all.length];
        final g = game;
        final rows = <Widget>[
          if (g != null)
            _UpRow(
              lead: GameCover(game: g, radius: 12),
              title: g.name,
              subtitle: [
                if (suspended) 'Paused',
                g.system.shortName,
                if (g.lastPlayed != null) Kit.ago(g.lastPlayed!),
              ].join(' · '),
              label: suspended ? 'Resume' : 'Continue',
              primary: true,
              onTap: onResume ?? () {},
            ),
          if (f != null)
            _UpRow(
              lead: GameCover(
                game:
                    StoreScope.of(context).games
                        .where((x) => x.id == f.gameId)
                        .firstOrNull ??
                    Game(
                      id: f.gameId,
                      name: f.title,
                      system: f.system,
                      fileName: f.rom,
                      addedAt: DateTime(2026),
                    ),
                radius: 12,
              ),
              title: f.challenge,
              subtitle: 'Timed challenge · ${f.seconds} s',
              label: 'Play ${f.challenge}',
              primary: false,
              onTap: () => playNow(context, game: f),
            ),
        ];
        if (rows.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: OrbitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            radius: 24,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    Container(
                      height: 0.5,
                      margin: const EdgeInsets.only(left: 86),
                      color: const Color(0x1FFFFFFF),
                    ),
                  rows[i],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UpRow extends StatefulWidget {
  const _UpRow({
    required this.lead,
    required this.title,
    required this.subtitle,
    required this.label,
    required this.primary,
    required this.onTap,
  });
  final Widget lead;
  final String title;
  final String subtitle;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  State<_UpRow> createState() => _UpRowState();
}

class _UpRowState extends State<_UpRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.label}, ${widget.title}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: _down ? 0.55 : 1,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            child: Row(
              children: [
                SizedBox(width: 56, height: 56, child: widget.lead),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: CupertinoColors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: _dim),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (PlatformInfo.isIOS26OrHigher() &&
                    (ModalRoute.of(context)?.isCurrent ?? true))
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: AdaptiveButton.sfSymbol(
                      onPressed: widget.onTap,
                      useSmoothRectangleBorder: false,
                      color: widget.primary ? OrbitColors.glow : null,
                      style: widget.primary
                          ? AdaptiveButtonStyle.prominentGlass
                          : AdaptiveButtonStyle.glass,
                      sfSymbol: const SFSymbol(
                        'play.fill',
                        size: 16,
                        color: CupertinoColors.white,
                      ),
                    ),
                  )
                else
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.primary
                          ? OrbitColors.glow
                          : CupertinoColors.white,
                      boxShadow: widget.primary
                          ? const [
                              BoxShadow(
                                color: Color(0x669B6BFF),
                                blurRadius: 16,
                                offset: Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Icon(
                        CupertinoIcons.play_fill,
                        size: 16,
                        color: widget.primary
                            ? CupertinoColors.white
                            : CupertinoColors.black,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayTab extends StatelessWidget {
  const _PlayTab();

  Future<void> _code(BuildContext context) async {
    final c = await askChallengeCode(context);
    if (c != null && context.mounted) await playNow(context, challenge: c);
  }

  Future<void> _boards(BuildContext context) async {
    final trouble = await GameCenter.instance.open(StoreScope.read(context));
    if (trouble == null || !context.mounted) return;
    if (trouble == GameCenterTrouble.signedOut) {
      await inform(
        context,
        'Not Signed In',
        'Sign in to Game Center in the Settings app, then try again.',
      );
    } else {
      await inform(
        context,
        'Leaderboards Not Available',
        'Game Center cannot be reached right now. Your best scores are still '
            'kept on this device.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return SafeArea(
      bottom: false,
      child: FutureBuilder<List<FeaturedGame>>(
        future: FeaturedGame.catalog(),
        builder: (context, snap) {
          final games = snap.data ?? const <FeaturedGame>[];
          final side = math.max(
            16.0,
            (MediaQuery.sizeOf(context).width - 720) / 2,
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(side, 8, side, 130),
            children: [
              const Text(
                'Play',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: CupertinoColors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Three games made for Retrova, 60 seconds each.',
                style: TextStyle(fontSize: 16, color: _dim),
              ),
              const SizedBox(height: 18),
              for (final f in games)
                _RunCard(game: f, best: store.settings.bests[f.id]?.score),
              const SizedBox(height: 10),
              _PlayRow(
                symbol: 'person.3.fill',
                fallback: CupertinoIcons.person_3_fill,
                title: 'Party',
                text: 'Take turns on one device, up to eight players',
                onTap: () => openParty(context),
              ),
              _PlayRow(
                symbol: 'number',
                fallback: CupertinoIcons.number,
                title: 'Have a Code?',
                text: "Play a friend's challenge",
                onTap: () => _code(context),
              ),
              _PlayRow(
                symbol: 'trophy.fill',
                fallback: CupertinoIcons.rosette,
                title: 'Leaderboards',
                text: 'Your best scores in Game Center',
                onTap: () => _boards(context),
              ),
              ListenableBuilder(
                listenable: store.journal,
                builder: (context, _) {
                  final week = store.journal.week(DateTime.now()).total;
                  return _PlayRow(
                    symbol: 'book.closed.fill',
                    fallback: CupertinoIcons.book_fill,
                    title: 'Journal',
                    text: week == 0
                        ? 'What you played, and for how long'
                        : '${playTime(week)} in the last 7 days',
                    onTap: () => openJournal(context),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RunCard extends StatelessWidget {
  const _RunCard({required this.game, this.best});
  final FeaturedGame game;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final f = game;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OrbitCard(
        radius: 24,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            SizedBox(width: 92, height: 92, child: FeaturedCover(f)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.challenge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: CupertinoColors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    f.rules.split('. ').first,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      color: _dim,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          best == null
                              ? 'Not played yet'
                              : 'Best ${groupDigits(best!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: best == null
                                ? _dim
                                : const Color(0xFFB896FF),
                          ),
                        ),
                      ),
                      Semantics(
                        label: f.challenge,
                        child: _Pill(
                          label: 'Play',
                          icon: CupertinoIcons.play_fill,
                          filled: true,
                          onTap: () => playNow(context, game: f),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayRow extends StatelessWidget {
  const _PlayRow({
    required this.symbol,
    required this.fallback,
    required this.title,
    required this.text,
    required this.onTap,
  });
  final String symbol;
  final IconData fallback;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title. $text',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Kit.hair, width: 0.5)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: OIcon(
                symbol,
                fallback: fallback,
                size: 20,
                color: const Color(0xFFB896FF),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(text, style: const TextStyle(fontSize: 14, color: _dim)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(CupertinoIcons.chevron_right, size: 15, color: _dim),
          ],
        ),
      ),
    ),
  );
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.tab,
    required this.onTab,
    required this.onSearch,
    required this.searching,
  });
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onSearch;
  final bool searching;

  static const _tabs = [
    ('Library', 'square.grid.2x2.fill', CupertinoIcons.square_grid_2x2_fill),
    ('Play', 'flag.checkered', CupertinoIcons.flag_fill),
    ('Skins', 'gamecontroller.fill', CupertinoIcons.game_controller_solid),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Glass(
            radius: 31,
            child: SizedBox(
              height: 62,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == tab,
                          label: _tabs[i].$1,
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTab(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 50,
                              decoration: BoxDecoration(
                                color: i == tab
                                    ? const Color(0x1FFFFFFF)
                                    : const Color(0x00FFFFFF),
                                borderRadius: BorderRadius.circular(25),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  OIcon(
                                    _tabs[i].$2,
                                    fallback: _tabs[i].$3,
                                    size: 21,
                                    color: i == tab
                                        ? CupertinoColors.white
                                        : _dim,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _tabs[i].$1,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: i == tab
                                          ? CupertinoColors.white
                                          : _dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: searching ? 'Close Search' : 'Search',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onSearch,
            child: _Glass(
              radius: 31,
              child: SizedBox(
                width: 62,
                height: 62,
                child: Icon(
                  searching ? CupertinoIcons.xmark : CupertinoIcons.search,
                  color: CupertinoColors.white,
                  size: 22,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child, required this.radius});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xB828282E),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x29FFFFFF), width: 0.5),
        ),
        child: child,
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
  });
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    if (PlatformInfo.isIOS26OrHigher() &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      return Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: math.max(78, 20.0 + label.length * 10),
          height: 40,
          child: AdaptiveButton(
            onPressed: onTap,
            label: label,
            color: filled ? OrbitColors.glow : null,
            textColor: CupertinoColors.white,
            style: filled
                ? AdaptiveButtonStyle.prominentGlass
                : AdaptiveButtonStyle.glass,
            useSmoothRectangleBorder: false,
          ),
        ),
      );
    }
    return _flutter();
  }

  Widget _flutter() => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: filled ? OrbitColors.glow : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: CupertinoColors.white),
              const SizedBox(width: 6),
            ],
            Text(
              label,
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

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onImport, required this.onPlayNow});
  final VoidCallback onImport;
  final VoidCallback onPlayNow;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, 110),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.game_controller_solid,
              size: 64,
              color: OrbitColors.glow,
            ),
            const SizedBox(height: 18),
            const Text(
              'Your Library Is Empty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Import game files you own, or try the\nthree games made for Retrova.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: OrbitColors.textDim,
                fontSize: 15,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 320,
              child: OrbitAction(
                label: 'Play Now',
                icon: CupertinoIcons.play_fill,
                onTap: onPlayNow,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 320,
              child: OrbitAction(
                label: 'Import Games',
                icon: CupertinoIcons.add,
                filled: false,
                onTap: onImport,
              ),
            ),
            const SizedBox(height: 4),
            CupertinoButton(
              onPressed: () => openGuide(context),
              child: const Text('How to Use Retrova'),
            ),
            Text(
              GameSystem.values.map((s) => s.shortName).join(' · '),
              textAlign: TextAlign.center,
              style: const TextStyle(color: OrbitColors.textDim, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlipTile extends StatefulWidget {
  const _FlipTile({
    super.key,
    required this.index,
    required this.columns,
    required this.appear,
    required this.child,
  });
  final int index;
  final int columns;

  final bool appear;
  final Widget child;

  @override
  State<_FlipTile> createState() => _FlipTileState();
}

class _FlipTileState extends State<_FlipTile>
    with SingleTickerProviderStateMixin {
  static const _crossGap = 14.0;
  static const _mainGap = 16.0;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  Size _size = Size.zero;
  Offset _from = Offset.zero;
  bool _entering = true;

  @override
  void initState() {
    super.initState();
    if (!widget.appear) {
      _c.value = 1;
      return;
    }
    final delay = Duration(milliseconds: 22 * math.min(widget.index, 14));
    Future<void>.delayed(delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void didUpdateWidget(_FlipTile old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index || _size == Size.zero) return;
    Offset at(int i) => Offset(
      (i % widget.columns) * (_size.width + _crossGap),
      (i ~/ widget.columns) * (_size.height + _mainGap),
    );
    final now = _entering ? Offset.zero : _from * (1 - _curve(_c.value));
    _from = at(old.index) + now - at(widget.index);
    _entering = false;
    _c.forward(from: 0);
  }

  static double _curve(double t) => Curves.easeOutCubic.transform(t);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      _size = c.biggest;
      return AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _curve(_c.value);
          if (_entering) {
            return Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
            );
          }
          return Transform.translate(offset: _from * (1 - t), child: child);
        },
      );
    },
  );
}

class _Swap extends StatelessWidget {
  const _Swap(this.text, {required this.style, this.maxLines, this.overflow});
  final String text;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 280),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.centerLeft,
      children: [...previous, ?current],
    ),
    transitionBuilder: (child, a) => FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    ),
    child: Text(
      text,
      key: ValueKey(text),
      maxLines: maxLines,
      overflow: overflow,
      style: style,
    ),
  );
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.onClose,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  static const _dim = Color(0x99EBEBF5);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.scale(
        scale: 0.85 + 0.15 * t,
        alignment: Alignment.centerRight,
        child: child,
      ),
    ),
    child: SizedBox(
      height: 50,
      child: Row(
        children: [
          GlassIconButton(
            symbol: 'square.grid.2x2.fill',
            fallback: CupertinoIcons.square_grid_2x2_fill,
            label: 'Close Search',
            size: 50,
            iconSize: 19,
            onTap: onClose,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SearchGlass(
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  const Icon(CupertinoIcons.search, size: 19, color: _dim),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CupertinoTextField.borderless(
                      controller: controller,
                      focusNode: focus,
                      placeholder: 'Games and Systems',
                      placeholderStyle: const TextStyle(
                        fontSize: 17,
                        color: _dim,
                      ),
                      style: const TextStyle(
                        fontSize: 17,
                        color: CupertinoColors.white,
                      ),
                      cursorColor: OrbitColors.glow,
                      textInputAction: TextInputAction.search,
                      keyboardAppearance: Brightness.dark,
                      autocorrect: false,
                      padding: EdgeInsets.zero,
                      onChanged: onChanged,
                    ),
                  ),
                  ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) => AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: controller.text.isEmpty ? 0 : 1,
                      child: Semantics(
                        button: true,
                        label: 'Clear',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            controller.clear();
                            onChanged('');
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 19,
                              color: _dim,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SearchGlass extends StatelessWidget {
  const _SearchGlass({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final native =
        PlatformInfo.isIOS26OrHigher() &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (native) {
      return SizedBox(
        height: 50,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AdaptiveButton(
                  onPressed: () {},
                  label: '',
                  style: AdaptiveButtonStyle.glass,
                  useSmoothRectangleBorder: false,
                ),
              ),
            ),
            Positioned.fill(child: child),
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            color: const Color(0x3D767680),
            border: Border.all(color: const Color(0x2EFFFFFF), width: 0.6),
          ),
          child: child,
        ),
      ),
    );
  }
}
