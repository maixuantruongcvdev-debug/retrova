import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../library/game_tiles.dart';
import '../widgets/glass_panel.dart';
import '../widgets/motion.dart';

enum PauseAction {
  resume,
  exit,
  saveState,
  loadState,
  cheats,
  fastForward,
  fastForwardSpeed,
  gameSpeed,
  speedrun,
  holdButtons,
  screenshot,
  achievements,
  saveClip,
  linkCable,

  newState,

  loadPicked,
}

String? pickedStateId;

Future<PauseAction?> showPauseMenu(
  BuildContext context, {
  required Game game,
  required bool fastForward,
  required bool holding,
  required PauseButtonPlacement placement,
  ui.Image? background,
  bool achievements = false,
  bool challenge = false,
  bool clips = false,
  int? link,
  bool speedrun = false,
  EdgeInsets Function(Size)? menuInsets,
}) {
  return Navigator.of(context).push<PauseAction>(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: Rise.entrance,
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, _, _) => _withMenuInsets(
        context,
        menuInsets,
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: _PauseOverlay(
            game: game,
            fastForward: fastForward,
            holding: holding,
            placement: placement,
            achievements: achievements,
            challenge: challenge,
            clips: clips,
            link: link,
            speedrun: speedrun,
          ),
        ),
      ),
      transitionsBuilder: (_, _, _, child) => child,
    ),
  );
}

PageRoute<T> glassRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
  opaque: false,
  barrierDismissible: false,
  transitionDuration: const Duration(milliseconds: 260),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (context, _, _) => builder(context),
  transitionsBuilder: (_, anim, _, child) {
    final t = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: t,
      builder: (_, _) => BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22 * t.value, sigmaY: 22 * t.value),
        child: ColoredBox(
          color: CupertinoColors.black.withValues(alpha: 0.45 * t.value),
          child: Opacity(opacity: t.value, child: child),
        ),
      ),
    );
  },
);

Widget _withMenuInsets(
  BuildContext context,
  EdgeInsets Function(Size)? insets,
  Widget child,
) {
  if (insets == null) return child;
  final mq = MediaQuery.of(context);
  final m = insets(mq.size);
  final p = mq.padding;
  return MediaQuery(
    data: mq.copyWith(
      padding: EdgeInsets.fromLTRB(
        math.max(p.left, m.left),
        math.max(p.top, m.top),
        math.max(p.right, m.right),
        math.max(p.bottom, m.bottom),
      ),
    ),
    child: child,
  );
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.game,
    required this.fastForward,
    required this.holding,
    required this.placement,
    this.achievements = false,
    this.challenge = false,
    this.clips = false,
    this.link,
    this.speedrun = false,
  });

  final int? link;

  final bool speedrun;

  final bool achievements;

  final bool challenge;

  final bool clips;

  final Game game;
  final bool fastForward;
  final bool holding;
  final PauseButtonPlacement placement;

  static const _speeds = [2.0, 3.0, 4.0, 8.0];
  static const _slow = [1.0, 0.75, 0.5];

  @override
  Widget build(BuildContext context) {
    void pop(PauseAction a) => Navigator.of(context).pop(a);
    final store = StoreScope.read(context);
    final top = placement == PauseButtonPlacement.top;

    final states = challenge
        ? const <SaveState>[]
        : store.statesFor(game.id).take(8).toList();
    final latest = states.firstOrNull;

    final keys = <_Key>[
      if (!challenge)
        _Key(
          'plus',
          CupertinoIcons.add,
          'Save State',
          () => pop(PauseAction.newState),
          caption: 'Save',
        ),
      _Key(
        'camera.fill',
        CupertinoIcons.camera_fill,
        'Screenshot',
        () => pop(PauseAction.screenshot),
        caption: 'Photo',
      ),
      if (!challenge) ...[
        _Key(
          'bolt.fill',
          CupertinoIcons.bolt_fill,
          'Cheat Codes',
          () => pop(PauseAction.cheats),
          caption: 'Cheats',
        ),
        _Key(
          'pin.fill',
          CupertinoIcons.pin_fill,
          'Hold Buttons',
          () => pop(PauseAction.holdButtons),
          caption: 'Hold',
          active: holding,
        ),
        _Key(
          'square.stack.3d.up.fill',
          CupertinoIcons.square_stack_3d_up_fill,
          'Load State',
          () => pop(PauseAction.loadState),
          caption: 'All States',
        ),
        _Key(
          'gauge.with.dots.needle.67percent',
          CupertinoIcons.speedometer,
          'Fast Forward Speed',
          null,
          caption:
              'Speed ${store.settings.fastForwardFor(game).toStringAsFixed(0)}×',
          wrap: (child) => AdaptivePopupMenuButton.widget<double>(
            items: [
              for (final s in _speeds)
                AdaptivePopupMenuItem<double>(
                  label: '${s.toStringAsFixed(0)}×',
                  value: s,
                  selected: store.settings.fastForwardFor(game) == s,
                ),
            ],
            onSelected: (i, _) async {
              game.fastForwardSpeed = _speeds[i];
              await store.save();
              if (context.mounted) pop(PauseAction.fastForwardSpeed);
            },
            child: child,
          ),
        ),
        _Key(
          'tortoise.fill',
          CupertinoIcons.tortoise_fill,
          'Slow Motion',
          null,
          caption: store.settings.gameSpeed == 1
              ? 'Slow Motion'
              : 'Slow ${store.settings.gameSpeed}×',
          active: store.settings.gameSpeed != 1,
          wrap: (child) => AdaptivePopupMenuButton.widget<double>(
            items: [
              for (final s in _slow)
                AdaptivePopupMenuItem<double>(
                  label: s == 1 ? 'Normal Speed' : '$s×',
                  value: s,
                  selected: store.settings.gameSpeed == s,
                ),
            ],
            onSelected: (i, _) async {
              store.settings.gameSpeed = _slow[i];
              await store.save();
              if (context.mounted) pop(PauseAction.gameSpeed);
            },
            child: child,
          ),
        ),
        _Key(
          'timer',
          CupertinoIcons.timer,
          'Speedrun Timer',
          () => pop(PauseAction.speedrun),
          caption: 'Speedrun',
          active: speedrun,
        ),
      ],
      if (clips)
        _Key(
          'play.rectangle.on.rectangle.fill',
          CupertinoIcons.film,
          'Last 15 Seconds',
          () => pop(PauseAction.saveClip),
          caption: 'Save Clip',
        ),
      if (link != null)
        _Key(
          'cable.connector',
          CupertinoIcons.link,
          'Link Cable',
          () => pop(PauseAction.linkCable),
          active: link == 2,
        ),
      if (achievements)
        _Key(
          'trophy.fill',
          CupertinoIcons.rosette,
          'Achievements',
          () => pop(PauseAction.achievements),
        ),
    ];
    final round = keys.take(4).toList();
    final square = keys.skip(4).toList();

    Widget nowPlaying(double side) {
      // 28 of padding and the glass edge; the three buttons share the rest.
      final inner = side - 30;
      final glyph = math.min(44.0, (inner - 36) / 2);
      final resume = (inner - 2 * glyph).clamp(36.0, 56.0);
      return _Module(
        width: side,
        height: side,
        riseContent: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScopedRise(
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: GameCover(game: game, radius: 10),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.15,
                            fontWeight: FontWeight.w600,
                            color: CupertinoColors.white,
                          ),
                        ),
                        Text(
                          game.system.shortName,
                          style: const TextStyle(fontSize: 12, color: _dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ScopedRise(
                  child: _Glyph(
                    'backward.fill',
                    CupertinoIcons.backward_fill,
                    latest == null ? 'Load State' : 'Load Last State',
                    width: glyph,
                    enabled: !challenge,
                    onTap: () {
                      if (latest == null) return pop(PauseAction.loadState);
                      pickedStateId = latest.id;
                      pop(PauseAction.loadPicked);
                    },
                  ),
                ),
                _GlassKey(
                  const _Key(
                    'play.fill',
                    CupertinoIcons.play_fill,
                    'Resume',
                    null,
                    active: true,
                  ),
                  size: resume,
                  onTap: () => pop(PauseAction.resume),
                ),
                ScopedRise(
                  child: _Glyph(
                    'forward.fill',
                    CupertinoIcons.forward_fill,
                    'Fast Forward',
                    width: glyph,
                    enabled: !challenge,
                    active: fastForward,
                    onTap: () => pop(PauseAction.fastForward),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget cluster(double side) => _Module(
      width: side,
      height: side,
      riseContent: false,
      padding: EdgeInsets.all(side * 0.06),
      child: GridView.count(
        crossAxisCount: 2,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (final k in round)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GlassKey(k, size: side * 0.28),
                const SizedBox(height: 5),
                ScopedRise(
                  child: Text(
                    k.caption,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _dim,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    Widget wides(
      double width,
      double gap,
      Widget Function(int j, Widget w) rise,
    ) => Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final (j, k) in square.indexed)
          rise(j, _Wide(k, width: (width - gap) / 2)),
      ],
    );

    Widget strip(double width, double u) => _Module(
      width: width,
      height: u + 30,
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 10),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final st in states)
            Semantics(
              button: true,
              label: 'Load ${_label(st)}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  pickedStateId = st.id;
                  pop(PauseAction.loadPicked);
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          store.stateThumb(st),
                          fit: BoxFit.cover,
                          width: u * 1.1,
                          height: u * 0.72,
                          errorBuilder: (_, _, _) => SizedBox(
                            width: u * 1.1,
                            height: u * 0.72,
                            child: const ColoredBox(color: Color(0xFF2A2A30)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _label(st),
                        style: const TextStyle(fontSize: 11, color: _dim),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final header = Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: '${game.name} paused',
            excludeSemantics: true,
            child: const ScopedRise(
              child: Text(
                'Paused',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _dim,
                ),
              ),
            ),
          ),
        ),
        _LibraryButton(onTap: () => pop(PauseAction.exit)),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        const gap = 14.0;
        final pad = MediaQuery.paddingOf(context);
        final w = c.maxWidth - pad.left - pad.right - 48;
        final h = c.maxHeight - pad.top - pad.bottom - 32;
        final roomy = MediaQuery.sizeOf(context).shortestSide >= 600;
        final wide =
            w > h &&
            !roomy &&
            2 * math.min((w - 5 * 14.0) / 6, (h - 84) / 2) + 14 >= 140;
        final cap = roomy ? 540.0 : 380.0;
        final rows = (square.length / 2).ceil();
        final last = wide
            ? 2 + 0.3 * math.max(0, square.length - 1)
            : math.max(1.25, 2.0 + rows + (states.isNotEmpty ? 0 : -1));
        Widget rise(double order, Widget child, {bool glass = true}) {
          // The second tile of the last row can come after [last].
          final o = math.max(0.0, top ? order : last - order);
          return glass
              ? RiseScope(order: o, count: last + 1, child: child)
              : Rise(order: o, count: last + 1, child: child);
        }

        late final Widget grid;
        if (wide) {
          final u = math.min((w - 5 * gap) / 6, (h - 70 - gap) / 2);
          // The named keys need more room than the pictures.
          final side = square.isEmpty
              ? 2 * u + gap
              : math.min(2 * u + gap, math.max(150.0, w * 0.26));
          final rest = math.min(w - 2 * side - 2 * gap, 2 * 180 + gap);
          grid = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              rise(0.6, nowPlaying(side)),
              const SizedBox(width: gap),
              rise(1, cluster(side)),
              if (square.isNotEmpty) ...[
                const SizedBox(width: gap),
                SizedBox(
                  width: rest,
                  child: wides(rest, gap, (j, w) => rise(2 + 0.3 * j, w)),
                ),
              ],
            ],
          );
        } else {
          final width = math.min(w, cap);
          final u = (width - 3 * gap) / 4;
          final side = 2 * u + gap;
          grid = SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    rise(1, nowPlaying(side)),
                    const SizedBox(width: gap),
                    rise(1.25, cluster(side)),
                  ],
                ),
                if (square.isNotEmpty) ...[
                  const SizedBox(height: gap),
                  wides(
                    width,
                    gap,
                    (j, w) => rise(2 + j ~/ 2 + 0.25 * (j % 2), w),
                  ),
                ],
                if (states.isNotEmpty) ...[
                  const SizedBox(height: gap),
                  rise(2.0 + rows, strip(width, u)),
                ],
              ],
            ),
          );
        }
        return Stack(
          children: [
            const Positioned.fill(child: MenuBackdrop()),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: 'Resume',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => pop(PauseAction.resume),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Align(
                  alignment: top || h < 420
                      ? Alignment.topCenter
                      : Alignment.bottomCenter,
                  child: SingleChildScrollView(
                    reverse: !top && h >= 420,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        rise(
                          0,
                          SizedBox(
                            width: wide ? null : math.min(w, cap),
                            child: header,
                          ),
                        ),
                        const SizedBox(height: 14),
                        grid,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static String _label(SaveState s) {
    final name = s.name;
    if (name != null && name.isNotEmpty) return name;
    final d = DateTime.now().difference(s.createdAt);
    final ago = d.inMinutes < 60
        ? '${math.max(1, d.inMinutes)}m'
        : d.inHours < 24
        ? '${d.inHours}h'
        : '${d.inDays}d';
    final kind = switch (s.kind) {
      StateKind.auto => 'Auto',
      StateKind.quick => 'Quick',
      StateKind.manual => 'State',
    };
    return '$kind · $ago';
  }
}

class RoundControl extends StatelessWidget {
  const RoundControl({
    super.key,
    required this.symbol,
    required this.fallback,
    required this.label,
    required this.onTap,
    this.tint,
    this.size = 52,
  });
  final String symbol;
  final IconData fallback;
  final String label;
  final VoidCallback onTap;

  final Color? tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    final width = 44.0 + label.length * 9;
    if (nativeGlassOk(context)) {
      return Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: width,
          height: size,
          child: AdaptiveButton(
            onPressed: onTap,
            label: label,
            color: tint,
            textColor: CupertinoColors.white,
            style: tint != null
                ? AdaptiveButtonStyle.prominentGlass
                : AdaptiveButtonStyle.glass,
            size: AdaptiveButtonSize.large,
            useSmoothRectangleBorder: false,
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tint ?? const Color(0x40FFFFFF),
            borderRadius: BorderRadius.circular(size / 2),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: CupertinoColors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class PauseTile extends StatelessWidget {
  const PauseTile(
    this.symbol,
    this.label, {
    super.key,
    required this.onTap,
    this.onLongPress,
    this.active = false,
  });
  final String symbol;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: _Module(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            OIcon(
              symbol,
              fallback: CupertinoIcons.circle,
              size: 19,
              color: active ? OrbitColors.glow : CupertinoColors.white,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.white,
                ),
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 14,
              color: Color(0x66FFFFFF),
            ),
          ],
        ),
      ),
    ),
  );
}

const _dim = Color(0x99EBEBF5);

class _Key {
  const _Key(
    this.symbol,
    this.fallback,
    this.label,
    this.onTap, {
    this.active = false,
    String? caption,
    this.wrap,
  }) : caption = caption ?? label;
  final String symbol;
  final IconData fallback;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  final String caption;

  final Widget Function(Widget child)? wrap;
}

class _Module extends StatelessWidget {
  const _Module({
    required this.child,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(14),
    this.riseContent = true,
  });
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsets padding;
  final bool riseContent;

  @override
  Widget build(BuildContext context) => GlassPanel(
    width: width,
    height: height,
    radius: height != null && height! < 80 ? height! / 2 : 28,
    padding: padding,
    riseContent: riseContent,
    child: child,
  );
}

class _GlassKey extends StatefulWidget {
  const _GlassKey(this.k, {required this.size, this.onTap});
  final _Key k;
  final double size;
  final VoidCallback? onTap;

  @override
  State<_GlassKey> createState() => _GlassKeyState();
}

class _GlassKeyState extends State<_GlassKey> {
  bool _down = false;
  MethodChannel? _channel;
  Animation<double>? _route;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  VoidCallback get _tap => widget.onTap ?? widget.k.onTap ?? () {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = ModalRoute.of(context)?.animation;
    if (a != _route) {
      _route?.removeStatusListener(_status);
      _route = a?..addStatusListener(_status);
    }
  }

  @override
  void dispose() {
    _route?.removeStatusListener(_status);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.reverse) {
      _channel?.invokeMethod<void>('hide', Rise.travel * 0.6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final size = widget.size;
    final tap = _tap;
    final on = k.active;
    if (nativeGlassOk(context)) {
      final rise = RiseScope.entering(context);
      return Semantics(
        button: true,
        label: k.label,
        toggled: k.label == 'Hold Buttons' ? on : null,
        excludeSemantics: true,
        child: SizedBox(
          width: size,
          height: size,
          child: UiKitView(
            viewType: 'orbit/glass_key',
            creationParams: {
              'symbol': k.symbol,
              'iconSize': size * 0.36,
              'active': on,
              'tint': OrbitColors.glow.toARGB32(),
              'delay': rise?.delaySeconds ?? 0.0,
              'distance': rise != null ? Rise.travel : 0.0,
            },
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: (id) {
              _channel = MethodChannel('orbit/glass_key/$id')
                ..setMethodCallHandler((call) async {
                  if (call.method == 'tap') _tap();
                });
            },
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: k.label,
      toggled: k.label == 'Hold Buttons' ? on : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: tap,
        child: AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: Motion.fast,
          curve: Motion.curve,
          child: AnimatedContainer(
            duration: Motion.fast,
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: on
                    ? [
                        Color.lerp(
                          OrbitColors.glow,
                          CupertinoColors.white,
                          0.18,
                        )!,
                        OrbitColors.glow,
                      ]
                    : _down
                    ? const [Color(0x59FFFFFF), Color(0x40FFFFFF)]
                    : const [Color(0x3DFFFFFF), Color(0x24FFFFFF)],
              ),
              border: Border.all(
                color: on ? const Color(0x40FFFFFF) : const Color(0x2EFFFFFF),
                width: 0.6,
              ),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: OrbitColors.glow.withValues(alpha: 0.45),
                        blurRadius: 14,
                      ),
                    ]
                  : null,
            ),
            child: OIcon(
              k.symbol,
              fallback: k.fallback,
              size: size * 0.36,
              color: CupertinoColors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(
    this.symbol,
    this.fallback,
    this.label, {
    required this.onTap,
    this.width = 44,
    this.enabled = true,
    this.active = false,
  });
  final double width;
  final String symbol;
  final IconData fallback;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    toggled: label == 'Fast Forward' ? active : null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: width,
        height: 44,
        child: Center(
          child: OIcon(
            symbol,
            fallback: fallback,
            size: math.min(24, width * 0.55),
            color: !enabled
                ? const Color(0x40FFFFFF)
                : active
                ? OrbitColors.glow
                : CupertinoColors.white,
          ),
        ),
      ),
    ),
  );
}

class _Wide extends StatelessWidget {
  const _Wide(this.k, {required this.width});
  final _Key k;
  final double width;

  @override
  Widget build(BuildContext context) {
    final w = k.wrap;
    return w == null
        ? GestureDetector(onTap: k.onTap, child: _face())
        : w(_face());
  }

  Widget _face() => Semantics(
    button: true,
    label: k.label,
    excludeSemantics: true,
    child: _Module(
      width: width,
      height: 56,
      padding: EdgeInsets.symmetric(horizontal: width < 160 ? 11 : 16),
      child: Row(
        children: [
          OIcon(
            k.symbol,
            fallback: k.fallback,
            size: 19,
            color: k.active ? OrbitColors.glow : CupertinoColors.white,
          ),
          SizedBox(width: width < 160 ? 8 : 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                k.caption,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: CupertinoColors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _LibraryButton extends StatelessWidget {
  const _LibraryButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Library',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: const GlassPanel(
        width: 104,
        height: 40,
        radius: 20,
        child: Center(
          child: Text(
            'Library',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: CupertinoColors.white,
            ),
          ),
        ),
      ),
    ),
  );
}
