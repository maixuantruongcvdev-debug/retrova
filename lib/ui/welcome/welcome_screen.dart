import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../challenge/play_now.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../library/game_tiles.dart';
import '../settings/skin_gallery.dart';
import '../widgets/motion.dart';
import 'files_art.dart';
import 'pad_game.dart';
import 'pixel_art.dart';
import 'welcome_button.dart';

/// Four steps from the first look to the first game. Can be skipped at any
/// point and opened again from Settings › About Retrova.
Route<void> welcomeRoute() => PageRouteBuilder<void>(
  fullscreenDialog: true,
  transitionDuration: Motion.slow,
  reverseTransitionDuration: Motion.slow,
  pageBuilder: (_, _, _) => const WelcomeScreen(),
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Motion.curve),
    child: child,
  ),
);

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const _count = 4;

  final _pages = PageController();
  late final Ticker _ticker = createTicker(
    (t) => _time.value = t.inMicroseconds / 1e6,
  );
  final _time = ValueNotifier<double>(0);
  final _pad = ValueNotifier<Set<PadButton>>(const {});
  int _page = 0;
  bool _still = false;
  bool _playing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current && !_still && !_ticker.isActive) _ticker.start();
    if ((!current || _still) && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pages.dispose();
    _time.dispose();
    _pad.dispose();
    super.dispose();
  }

  void _go(int page) {
    HapticFeedback.selectionClick();
    if (_still) return _pages.jumpToPage(page);
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _welcomed() async {
    final store = StoreScope.read(context);
    if (store.settings.welcomed) return;
    store.settings.welcomed = true;
    await store.save();
  }

  void _close() {
    _welcomed();
    Navigator.of(context).pop();
  }

  /// The game opens over this screen, which then steps out of the way, so
  /// leaving the game lands in the library.
  void _play() {
    if (_playing) return;
    _playing = true;
    HapticFeedback.mediumImpact();
    _welcomed();
    final route = ModalRoute.of(context)!;
    final navigator = Navigator.of(context);
    late final AnimationStatusListener covered;
    covered = (status) {
      if (status != AnimationStatus.completed) return;
      route.secondaryAnimation!.removeStatusListener(covered);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) navigator.removeRoute(route);
      });
    };
    route.secondaryAnimation!.addStatusListener(covered);
    playNow(context);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _count - 1;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height && size.height < 620;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([_pages, _time]),
            builder: (context, _) => RepaintBoundary(
              child: CustomPaint(
                painter: PixelStarsPainter(
                  time: _time.value,
                  shift: _pages.positions.isEmpty ? 0 : _pages.page ?? 0,
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.45),
                radius: 1,
                colors: [Color(0x4D5B3BFF), Color(0x00000000)],
              ),
            ),
          ),
          // Dims the stars behind the words.
          if (!wide)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xB3000000)],
                  stops: [0.5, 0.66],
                ),
              ),
            ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 900 : 640),
                child: Column(
                  children: [
                    _top(last),
                    Expanded(
                      child: PageView(
                        controller: _pages,
                        // Lets the glow of the pictures run on.
                        clipBehavior: Clip.none,
                        onPageChanged: (i) => setState(() => _page = i),
                        children: [
                          _Step(
                            wide: wide,
                            title: 'Welcome to Retrova',
                            text: 'Quick games to share with friends, and the classics you own.',
                            art: _planet(),
                            extra: _Systems(wide: wide),
                          ),
                          _Step(
                            wide: wide,
                            title: 'Bring Your Games',
                            text:
                                'Add them from Files or AirDrop. Each one gets '
                                'a cover from its own title screen.',
                            art: const RepaintBoundary(child: FilesArt()),
                          ),
                          _Step(
                            wide: wide,
                            title: 'Try the Controller',
                            text:
                                'Fly with the D-pad, fire with A. Like '
                                'another color? Tap it and it is yours.',
                            art: _TryPad(pressed: _pad, live: _page == 2),
                          ),
                          _Step(
                            wide: wide,
                            title: 'Ready to Play?',
                            text:
                                'Start with Signal, one of three games made for '
                                'Retrova. You have 60 seconds.',
                            art: _cover(),
                            extra: const _Extras(),
                          ),
                        ],
                      ),
                    ),
                    _buttons(last, wide),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _top(bool last) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 12, 4),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'Step ${_page + 1} of $_count',
            child: Row(
              children: [
                for (var i = 0; i < _count; i++)
                  AnimatedContainer(
                    duration: Motion.normal,
                    curve: Motion.curve,
                    width: i == _page ? 30 : 10,
                    height: 6,
                    margin: const EdgeInsets.only(right: 6),
                    color: i == _page
                        ? OrbitColors.glow
                        : i < _page
                        ? const Color(0x809B6BFF)
                        : const Color(0x33FFFFFF),
                  ),
              ],
            ),
          ),
        ),
        AnimatedOpacity(
          duration: Motion.fast,
          opacity: last ? 0 : 1,
          child: IgnorePointer(
            ignoring: last,
            child: ExcludeSemantics(
              excluding: last,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onPressed: _close,
                child: const Text(
                  'Skip',
                  style: TextStyle(fontSize: 17, color: OrbitColors.textDim),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buttons(bool last, bool wide) {
    final main = WelcomeButton(
      label: last ? 'Play Signal Sprint' : 'Next',
      icon: last ? CupertinoIcons.play_fill : null,
      onTap: last ? _play : () => _go(_page + 1),
    );
    final second = AnimatedOpacity(
      duration: Motion.normal,
      opacity: last ? 1 : 0,
      child: IgnorePointer(
        ignoring: !last,
        child: ExcludeSemantics(
          excluding: !last,
          child: CupertinoButton(
            onPressed: _close,
            child: const Text(
              'Go to My Library',
              style: TextStyle(fontSize: 17, color: CupertinoColors.white),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 8, 24, wide ? 8 : 0),
      child: wide
          ? Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                second,
                const SizedBox(width: 12),
                SizedBox(width: 280, child: main),
              ],
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(children: [main, second]),
            ),
    );
  }

  Widget _planet() => ValueListenableBuilder(
    valueListenable: _time,
    builder: (context, t, _) => Transform.translate(
      offset: Offset(0, (math.sin(t * 1.2) * 3).roundToDouble() * 2),
      child: CustomPaint(
        size: Size.infinite,
        painter: PixelPlanetPainter(turn: 0.45 + t * 0.07),
      ),
    ),
  );

  Widget _cover() => ValueListenableBuilder(
    valueListenable: _time,
    builder: (context, t, child) => Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..translateByDouble(0, math.sin(t * 1.4) * 5, 0, 1)
        ..rotateY(math.sin(t * 0.9) * 0.22)
        ..rotateX(math.cos(t * 0.7) * 0.08),
      child: child,
    ),
    child: Center(
      child: FractionallySizedBox(
        widthFactor: 0.82,
        heightFactor: 0.82,
        child: FittedBox(
          child: Semantics(
            image: true,
            label: 'Signal',
            child: Container(
              width: 260,
              height: 260,
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(34)),
                boxShadow: [
                  BoxShadow(color: Color(0x805B3BFF), blurRadius: 70),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                child: const CustomPaint(
                  painter: FeaturedCoverPainter('signal'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.wide,
    required this.title,
    required this.text,
    required this.art,
    this.extra,
  });
  final bool wide;
  final String title;
  final String text;
  final Widget art;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final align = wide ? TextAlign.start : TextAlign.center;
    final words = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: wide
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: align,
              // Already large; the room goes to the words below.
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.12),
              style: const TextStyle(
                fontSize: 32,
                height: 1.12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: CupertinoColors.white,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: align,
            style: const TextStyle(
              fontSize: 17,
              height: 1.35,
              color: Color(0xB3EBEBF5),
            ),
          ),
          if (extra != null) ...[const SizedBox(height: 18), extra!],
        ],
      ),
    );
    if (wide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Expanded(child: art),
            const SizedBox(width: 28),
            Expanded(
              child: Center(child: SingleChildScrollView(child: words)),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            Expanded(child: art),
            const SizedBox(height: 16),
            // Large text takes the room it needs, but leaves the picture some.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.56),
              child: SingleChildScrollView(child: words),
            ),
          ],
        ),
      ),
    );
  }
}

class _Systems extends StatelessWidget {
  const _Systems({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: wide ? WrapAlignment.start : WrapAlignment.center,
    children: [
      for (final s in GameSystem.values)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: s.tint.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: s.tint.withValues(alpha: 0.5)),
          ),
          child: Text(
            s.shortName,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color.lerp(s.tint, CupertinoColors.white, 0.45),
            ),
          ),
        ),
    ],
  );
}

class _Extras extends StatelessWidget {
  const _Extras();

  static const _all = [
    ('flag.2.crossed.fill', CupertinoIcons.flag_fill, 'Race a\nfriend\'s run'),
    ('person.3.fill', CupertinoIcons.person_3_fill, 'Party for\n2 to 8'),
    ('tortoise.fill', CupertinoIcons.tortoise_fill, 'Slow motion\nand assists'),
  ];

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (symbol, fallback, text) in _all)
        Expanded(
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0x299B6BFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: OIcon(
                  symbol,
                  fallback: fallback,
                  size: 21,
                  color: const Color(0xFFC4A6FF),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                text,
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.12),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.white,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// A handheld that works. The color picked here is the one Game Boy games,
/// and so Signal in the next step, are played with.
class _TryPad extends StatelessWidget {
  const _TryPad({required this.pressed, required this.live});
  final ValueNotifier<Set<PadButton>> pressed;
  final bool live;

  static const _colors = [
    'atomic-clear',
    'berry',
    'teal',
    'kiwi',
    'dandelion',
    'pocket-classic',
  ];

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final id =
        store.settings.systemSkins[GameSystem.gbc.name] ??
        RetroSkin.classicFor(GameSystem.gbc).id;
    final skin = RetroSkin.byId(id) ?? RetroSkin.classicFor(GameSystem.gbc);
    return Column(
      children: [
        Expanded(
          child: SizedBox.expand(
            // Parts of the shell have a fixed size, so it is drawn at one size.
            child: FittedBox(
              // Sliding over the buttons must not turn the page.
              child: GestureDetector(
                onHorizontalDragStart: (_) {},
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(52),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x665B3BFF),
                        blurRadius: 50,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(52),
                    ),
                    child: SizedBox(
                      width: 300,
                      height: 469,
                      child: RetroPhonePreview(
                        skin: skin,
                        picture: live
                            ? PadGame(
                                pressed: pressed,
                                green: skin.family == RetroFamily.pocket,
                              )
                            : null,
                        onChanged: (b) => pressed.value = {...b},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final s in _colors.map((id) => RetroSkin.byId(id)!))
              Semantics(
                button: true,
                selected: s.id == id,
                label: s.name,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    store.settings.systemSkins[GameSystem.gbc.name] = s.id;
                    store.save();
                  },
                  child: SizedBox.square(
                    dimension: 46,
                    child: Center(
                      child: AnimatedContainer(
                        duration: Motion.fast,
                        width: s.id == id ? 36 : 28,
                        height: s.id == id ? 36 : 28,
                        decoration: BoxDecoration(
                          color: s.shell.withValues(alpha: 1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: s.id == id
                                ? CupertinoColors.white
                                : const Color(0x40FFFFFF),
                            width: s.id == id ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
