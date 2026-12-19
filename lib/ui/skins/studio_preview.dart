import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_decor.dart';
import '../game/controller_pad.dart';
import '../settings/skin_gallery.dart';
import '../welcome/pad_game.dart';
import 'studio_effects.dart';

/// Something on a controller that has its own colour.
enum SkinPart {
  body,
  pattern,
  dpad,
  buttons,
  shoulders,
  pills,
  frame,
  tv,
  letters,
  lights,
}

/// A [part], and for [SkinPart.buttons] which one: none means all of them.
typedef SkinSpot = ({SkinPart part, PadButton? button});

const bodySpot = (part: SkinPart.body, button: null);

/// What a finger on the console does.
enum StudioMode { parts, stickers, draw }

/// How the finger paints in [StudioMode.draw]. Without a [color] it erases.
class StudioBrush {
  const StudioBrush({
    this.color,
    this.size = 1,
    this.mirror = false,
    this.fill = false,
  });
  final Color? color;
  final int size;
  final bool mirror;
  final bool fill;
}

/// The console as it looks in a game, playable, with every part to tap,
/// stickers to move and a body to paint on.
class StudioPreview extends StatefulWidget {
  const StudioPreview({
    super.key,
    required this.skin,
    this.selected,
    this.onSpot,
    this.live = true,
    this.mode = StudioMode.parts,
    this.wave = 0,
    this.brush = const StudioBrush(),
    this.picked,
    this.onPick,
    this.onSkin,
    this.onTakeBack,
  });

  final RetroSkin skin;
  final SkinSpot? selected;
  final ValueChanged<SkinSpot>? onSpot;

  /// With the little game on its screen.
  final bool live;

  final StudioMode mode;

  /// With every new number the new look spreads over the old one.
  final int wave;
  final StudioBrush brush;

  /// The sticker that is being changed.
  final int? picked;
  final ValueChanged<int?>? onPick;

  /// A sticker was moved or a square painted. The first change of every touch
  /// is a new step.
  final void Function(RetroSkin skin, {required bool step})? onSkin;

  /// The last step was not meant: a second finger came down to zoom.
  final VoidCallback? onTakeBack;

  static const size = Size(390, 640);

  static BorderRadius radiusOf(RetroFamily f) => switch (f) {
    RetroFamily.pocket || RetroFamily.color => const BorderRadius.only(
      topLeft: Radius.circular(26),
      topRight: Radius.circular(26),
      bottomLeft: Radius.circular(26),
      bottomRight: Radius.circular(74),
    ),
    _ => BorderRadius.circular(40),
  };

  @override
  State<StudioPreview> createState() => StudioPreviewState();
}

class StudioPreviewState extends State<StudioPreview>
    with TickerProviderStateMixin {
  final _pressed = ValueNotifier<Set<PadButton>>(const {});
  final _shot = GlobalKey();

  late final _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final _wave =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 760),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _dropOld();
      });
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );
  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );

  /// How the console looked before the last change.
  ui.Image? _old;
  Offset _origin = const Offset(195, 480);
  List<StudioSpark> _sparks = const [];
  Offset _tilt = Offset.zero;

  bool get _calm => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _dropOld() {
    _old?.dispose();
    _old = null;
  }

  @override
  void didUpdateWidget(StudioPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected && widget.selected != null) {
      _flash.forward(from: 0);
    }
    if (widget.mode != oldWidget.mode) {
      _tilt = Offset.zero;
      _fingers.clear();
      _zoom = 1;
      _pan = Offset.zero;
    }
    if (widget.wave != oldWidget.wave && !_calm) {
      final rings = widget.mode == StudioMode.parts ? _rings() : const [];
      _origin = rings.isEmpty ? const Offset(195, 480) : rings.first.center;
      _spread();
    }
  }

  /// Keeps a picture of the old look, for the new one to wash away.
  void _spread() {
    final box =
        _shot.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null || !box.hasSize) return;
    if (kDebugMode && box.debugNeedsPaint) return;
    _dropOld();
    _old = box.toImageSync(pixelRatio: 1.6);
    _sparks = StudioSpark.ring(_origin, widget.skin, 46);
    _wave.forward(from: 0);
  }

  /// A new sticker lands on the console.
  void land() {
    if (_calm) return;
    _drop.forward(from: 0);
  }

  /// Turns once around, with the back for a moment.
  Future<void> celebrate() async {
    if (_calm) return;
    setState(() {
      _tilt = Offset.zero;
      _sparks = StudioSpark.burst(
        StudioPreview.size.center(Offset.zero),
        widget.skin,
        90,
      );
    });
    await _spin.forward(from: 0).orCancel.catchError((_) {});
  }

  @override
  void dispose() {
    _pressed.dispose();
    _flash.dispose();
    _wave.dispose();
    _spin.dispose();
    _drop.dispose();
    _dropOld();
    super.dispose();
  }

  static const _size = StudioPreview.size;
  double get _padTop =>
      _size.height - RetroPhonePreview.padOf(widget.skin, _size);

  List<PadZone> get _zones => [
    for (final z in layoutPad(
      widget.skin.system,
      Size(_size.width, _size.height - _padTop),
      landscape: false,
    ))
      if (z.label != 'diag' && z.label != 'AB')
        PadZone(
          z.buttons,
          z.rect.shift(Offset(0, _padTop)),
          round: z.round,
          label: z.label,
        ),
  ];

  static const _dirs = {
    PadButton.up,
    PadButton.down,
    PadButton.left,
    PadButton.right,
  };

  static SkinSpot? _spotOf(PadZone z) {
    if (z.buttons.isEmpty) return null;
    final b = z.buttons.first;
    if (_dirs.contains(b)) return (part: SkinPart.dpad, button: null);
    if (z.label == 'C') return (part: SkinPart.buttons, button: PadButton.cUp);
    if (z.round) return (part: SkinPart.buttons, button: b);
    if (b == PadButton.select || b == PadButton.start) {
      return (part: SkinPart.pills, button: null);
    }
    if (b == PadButton.l || b == PadButton.r || b == PadButton.z) {
      return (part: SkinPart.shoulders, button: null);
    }
    return b == PadButton.menu ? (part: SkinPart.letters, button: null) : null;
  }

  void _tap(Offset p) {
    final onSpot = widget.onSpot;
    if (onSpot == null) return;
    final zones = _zones;
    for (final z in zones) {
      final hit = z.round
          ? (p - z.rect.center).distance <= z.rect.width / 2
          : z.rect.inflate(4).contains(p);
      if (hit) return onSpot(_spotOf(z) ?? bodySpot);
    }
    final skin = widget.skin;
    final screen = RetroPhonePreview.screenOf(skin, _size);
    if (screen.contains(p)) return;
    final frame = (part: SkinPart.frame, button: null);
    if (skin.handheld && _frame(screen).contains(p)) return onSpot(frame);
    if (skin.family == RetroFamily.nes) {
      final up = zones.firstWhere((z) => z.buttons.contains(PadButton.up));
      if (p.dy > up.rect.top - 26) return onSpot(frame);
    }
    if (skin.hasText && p.dy > screen.bottom && p.dy < _padTop) {
      final text = skin.handheld || p.dx < _size.width / 2;
      return onSpot((
        part: text ? SkinPart.letters : SkinPart.tv,
        button: null,
      ));
    }
    if (skin.tv && p.dy < _padTop) {
      return onSpot((part: SkinPart.tv, button: null));
    }
    onSpot(bodySpot);
  }

  Rect _frame(Rect s) => switch (widget.skin.family) {
    RetroFamily.pocket || RetroFamily.color => Rect.fromLTRB(
      s.left - 32,
      s.top - 28,
      s.right + 32,
      s.bottom + 18,
    ),
    _ => s.inflate(12),
  };

  List<RRect> _rings() {
    final spot = widget.selected;
    if (spot == null) return const [];
    RRect ring(Rect r, double radius) =>
        RRect.fromRectAndRadius(r, Radius.circular(radius));
    final zones = _zones;
    switch (spot.part) {
      case SkinPart.body || SkinPart.pattern:
        final top = widget.skin.tv ? _padTop + 12 : 4.0;
        return [
          ring(Rect.fromLTRB(4, top, _size.width - 4, _size.height - 4), 36),
        ];
      case SkinPart.dpad:
        final r = zones
            .where((z) => _dirs.containsAll(z.buttons) && z.buttons.isNotEmpty)
            .map((z) => z.rect)
            .reduce((a, b) => a.expandToInclude(b));
        return [ring(r.inflate(6), r.width)];
      case SkinPart.buttons:
        return [
          for (final z in zones)
            if (z.round && z.buttons.isNotEmpty)
              if (spot.button == null
                  ? z.label != 'C'
                  : spot.button == PadButton.cUp
                  ? z.label == 'C'
                  : z.buttons.contains(spot.button))
                ring(z.rect.inflate(2), z.rect.width),
        ];
      case SkinPart.shoulders:
        return [
          for (final z in zones)
            if (!z.round &&
                (z.buttons.contains(PadButton.l) ||
                    z.buttons.contains(PadButton.r) ||
                    z.buttons.contains(PadButton.z)))
              ring(z.rect.inflate(3), z.rect.height),
        ];
      case SkinPart.tv:
        final s = RetroPhonePreview.screenOf(widget.skin, _size);
        return [
          ring(
            Rect.fromLTRB(s.left - 22, s.top - 20, s.right + 22, s.bottom + 70),
            28,
          ),
        ];
      case SkinPart.lights:
        return [
          for (final z in zones)
            if (z.round && z.buttons.isNotEmpty)
              ring(z.rect.inflate(4), z.rect.width),
        ];
      case SkinPart.pills:
        return [
          for (final z in zones)
            if (z.buttons.contains(PadButton.select) ||
                z.buttons.contains(PadButton.start))
              ring(z.rect.inflate(3), z.rect.height),
        ];
      case SkinPart.frame:
        final s = RetroPhonePreview.screenOf(widget.skin, _size);
        if (widget.skin.handheld) return [ring(_frame(s).inflate(2), 16)];
        if (widget.skin.family != RetroFamily.nes) {
          return [
            for (final z in zones)
              if (z.round) ring(z.rect.inflate(2), z.rect.width),
          ];
        }
        final up = zones.firstWhere((z) => z.buttons.contains(PadButton.up));
        return [
          ring(
            Rect.fromLTRB(
              12,
              up.rect.top - 26,
              _size.width - 12,
              _size.height - 16,
            ),
            12,
          ),
        ];
      case SkinPart.letters:
        if (!widget.skin.hasText) return const [];
        final s = RetroPhonePreview.screenOf(widget.skin, _size);
        if (widget.skin.tv) {
          return [ring(Rect.fromLTWH(s.left - 16, s.bottom + 25, 104, 30), 10)];
        }
        final gb =
            widget.skin.family == RetroFamily.pocket ||
            widget.skin.family == RetroFamily.color;
        return [
          ring(
            Rect.fromLTWH(
              s.left - (gb ? 34 : 20),
              s.bottom + (gb ? 20 : 12),
              160,
              32,
            ),
            10,
          ),
        ];
    }
  }

  // ------------------------------------------------------------- fingers

  final _fingers = <int, Offset>{};
  double _zoom = 1;
  Offset _pan = Offset.zero;

  Offset _inside(Offset p) => (p - _pan) / _zoom;

  bool _stepped = false;
  void _set(RetroSkin skin) {
    widget.onSkin?.call(skin, step: !_stepped);
    _stepped = true;
  }

  void _pointerDown(PointerDownEvent e) {
    final p = e.localPosition;
    switch (widget.mode) {
      case StudioMode.parts:
        if (widget.onSpot == null) return;
        _tap(p);
        if (_calm) return;
        final c = _size.center(Offset.zero);
        setState(
          () => _tilt = Offset((p.dx - c.dx) / c.dx, (p.dy - c.dy) / c.dy),
        );
      case StudioMode.stickers:
        _fingers[e.pointer] = p;
        _stickerDown();
      case StudioMode.draw:
        _fingers[e.pointer] = p;
        _drawDown();
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.localPosition;
    if (widget.mode == StudioMode.stickers) _stickerMove();
    if (widget.mode == StudioMode.draw) _drawMove();
  }

  void _pointerUp(PointerEvent e) {
    if (_tilt != Offset.zero) setState(() => _tilt = Offset.zero);
    if (_fingers.remove(e.pointer) == null) return;
    if (_fingers.isEmpty) {
      _stepped = false;
      _pinching = false;
      _grip = null;
      _lastCell = null;
      if (_guide) setState(() => _guide = false);
    } else if (widget.mode == StudioMode.stickers) {
      _hold();
    }
  }

  // ------------------------------------------------------------- stickers

  SkinMap get _map => SkinMap(_size, padTop: _padTop);
  List<SkinSticker> get _stickers => widget.skin.extras.stickers;
  SkinSticker? get _sticker {
    final i = widget.picked;
    return i == null || i >= _stickers.length ? null : _stickers[i];
  }

  /// What the fingers took hold of: the sticker and where they were then.
  ({SkinSticker from, Offset center, Offset start, bool turn})? _grip;
  double _spanFrom = 1, _angleFrom = 0;
  bool _guide = false, _snapped = false;

  static const _handle = 30.0;

  /// The corners that delete, and that turn and resize.
  ({Offset delete, Offset turn})? _handles() {
    final s = _sticker;
    if (s == null) return null;
    final half = s.extent(_map.unit) / 2;
    final out = Offset(half.width + 12, half.height + 12);
    final c = _map.at(s.u, s.v);
    Offset corner(Offset d) {
      final p =
          c +
          Offset(
            d.dx * math.cos(s.angle) - d.dy * math.sin(s.angle),
            d.dx * math.sin(s.angle) + d.dy * math.cos(s.angle),
          );
      // Always within reach, also when the sticker hangs over the edge.
      return Offset(
        p.dx.clamp(20.0, _size.width - 20),
        p.dy.clamp(20.0, _size.height - 20),
      );
    }

    return (delete: corner(-out), turn: corner(out));
  }

  int? _stickerAt(Offset p) {
    for (var i = _stickers.length - 1; i >= 0; i--) {
      final s = _stickers[i];
      final d = p - _map.at(s.u, s.v);
      final x = d.dx * math.cos(-s.angle) - d.dy * math.sin(-s.angle);
      final y = d.dx * math.sin(-s.angle) + d.dy * math.cos(-s.angle);
      final half = s.extent(_map.unit) / 2;
      if (x.abs() <= half.width + 10 && y.abs() <= half.height + 10) return i;
    }
    return null;
  }

  void _stickerDown() {
    if (_fingers.length > 2) return;
    if (_fingers.length == 2) return _hold();
    final p = _fingers.values.first;
    if (_handles() case final h?) {
      if ((p - h.delete).distance < _handle) return _remove();
      if ((p - h.turn).distance < _handle) return _hold(turn: true);
    }
    final i = _stickerAt(p);
    if (i != widget.picked) {
      HapticFeedback.selectionClick();
      widget.onPick?.call(i);
    }
    if (i == null) return;
    final s = _stickers[i];
    _grip = (from: s, center: _map.at(s.u, s.v), start: p, turn: false);
  }

  void _hold({bool turn = false}) {
    final s = _sticker;
    if (s == null || _fingers.isEmpty) return;
    final at = _fingers.values.toList();
    final c = _map.at(s.u, s.v);
    final v = at.length > 1 ? at[1] - at[0] : at[0] - c;
    _spanFrom = math.max(v.distance, 1);
    _angleFrom = v.direction;
    _grip = (
      from: s,
      center: c,
      start: at.length > 1 ? (at[0] + at[1]) / 2 : at[0],
      turn: turn && at.length == 1,
    );
  }

  void _remove() {
    final i = widget.picked;
    if (i == null) return;
    HapticFeedback.mediumImpact();
    _set(
      widget.skin.remade(
        extras: widget.skin.extras.copy(stickers: [..._stickers]..removeAt(i)),
      ),
    );
    widget.onPick?.call(null);
  }

  void _stickerMove() {
    final g = _grip;
    final i = widget.picked;
    if (g == null || i == null || i >= _stickers.length) return;
    final at = _fingers.values.toList();
    final two = at.length > 1;
    final now = two ? (at[0] + at[1]) / 2 : at[0];
    var next = g.from;
    var snap = false, guide = false;
    if (two || g.turn) {
      final v = two ? at[1] - at[0] : at[0] - g.center;
      var angle = g.from.angle + v.direction - _angleFrom;
      // Straight and slanted are easy to hit.
      const step = math.pi / 4;
      final near = (angle / step).roundToDouble() * step;
      if ((angle - near).abs() < 0.07) {
        angle = near;
        snap = true;
      }
      next = next.copy(
        angle: angle,
        size: (g.from.size * v.distance / _spanFrom).clamp(
          SkinSticker.minSize,
          SkinSticker.maxSize,
        ),
      );
    }
    if (!g.turn) {
      if (!two && (now - g.start).distance < 3 && !_stepped) return;
      final p = g.center + now - g.start;
      var (u, v) = _map.of(p);
      if ((u - 0.5).abs() * _size.width < 7) {
        u = 0.5;
        snap = guide = true;
      }
      next = next.copy(
        u: u.clamp(0.0, 1.0),
        v: v.clamp(widget.skin.tv ? 1.04 : 0.0, 2.0),
      );
    }
    if (snap && !_snapped) HapticFeedback.selectionClick();
    _snapped = snap;
    if (guide != _guide) setState(() => _guide = guide);
    _set(
      widget.skin.remade(
        extras: widget.skin.extras.copy(stickers: [..._stickers]..[i] = next),
      ),
    );
  }

  // ------------------------------------------------------------- drawing

  bool _pinching = false;
  (int, int)? _lastCell;
  double _zoomFrom = 1, _pinchFrom = 1;
  Offset _focus = Offset.zero;

  (int, int)? _cellAt(Offset p) {
    final (u, v) = _map.of(p);
    if (u < 0 || u >= 1 || v < (widget.skin.tv ? 1 : 0) || v >= 2) return null;
    return ((u * SkinArt.columns).floor(), SkinArt.rowAt(v));
  }

  void _drawDown() {
    if (_fingers.length == 1) {
      final cell = _cellAt(_inside(_fingers.values.first));
      if (cell == null) return;
      _lastCell = cell;
      _dab(cell, cell);
      return;
    }
    if (_fingers.length != 2) return;
    if (!_pinching && _stepped) widget.onTakeBack?.call();
    final at = _fingers.values.toList();
    _pinching = true;
    _zoomFrom = _zoom;
    _pinchFrom = math.max((at[1] - at[0]).distance, 1);
    _focus = _inside((at[0] + at[1]) / 2);
  }

  void _drawMove() {
    if (_pinching) {
      if (_fingers.length < 2) return;
      final at = _fingers.values.toList();
      setState(() {
        _zoom = (_zoomFrom * (at[1] - at[0]).distance / _pinchFrom).clamp(
          1.0,
          4.0,
        );
        final p = (at[0] + at[1]) / 2 - _focus * _zoom;
        _pan = Offset(
          p.dx.clamp(_size.width * (1 - _zoom), 0.0),
          p.dy.clamp(_size.height * (1 - _zoom), 0.0),
        );
      });
      return;
    }
    if (widget.brush.fill) return;
    final cell = _cellAt(_inside(_fingers.values.first));
    if (cell == null || cell == _lastCell) return;
    _dab(_lastCell ?? cell, cell);
    _lastCell = cell;
  }

  void _dab((int, int) from, (int, int) to) {
    final brush = widget.brush;
    final art = widget.skin.extras.art ?? SkinArt.empty;
    final cells = <(int, int)>{};
    if (brush.fill) {
      cells.addAll(art.area(to.$1, to.$2));
      if (brush.mirror) {
        cells.addAll(art.area(SkinArt.columns - 1 - to.$1, to.$2));
      }
    } else {
      final steps = math.max(
        math.max((to.$1 - from.$1).abs(), (to.$2 - from.$2).abs()),
        1,
      );
      for (var i = 0; i <= steps; i++) {
        final x = (from.$1 + (to.$1 - from.$1) * i / steps).round();
        final y = (from.$2 + (to.$2 - from.$2) * i / steps).round();
        for (var dy = 0; dy < brush.size; dy++) {
          for (var dx = 0; dx < brush.size; dx++) {
            final cx = x + dx - (brush.size - 1) ~/ 2;
            final cy = y + dy - (brush.size - 1) ~/ 2;
            cells.add((cx, cy));
            if (brush.mirror) cells.add((SkinArt.columns - 1 - cx, cy));
          }
        }
      }
    }
    _set(
      widget.skin.remade(
        extras: widget.skin.extras.copy(art: (art.paint(cells, brush.color),)),
      ),
    );
  }

  // ------------------------------------------------------------- picture

  /// With a sticker that is still on its way down.
  RetroSkin get _shown {
    final i = widget.picked, t = _drop.value;
    if (t == 1 || i == null || i >= _stickers.length) return widget.skin;
    final s = _stickers[i];
    final k = 1 + (1 - Curves.easeOutBack.transform(t)) * 0.9;
    return widget.skin.remade(
      extras: widget.skin.extras.copy(
        stickers: [..._stickers]..[i] = s.copy(size: s.size * k),
      ),
    );
  }

  Widget _console(RetroSkin skin) => RepaintBoundary(
    key: _shot,
    child: RetroPhonePreview(
      skin: skin,
      // On the NES the painting is part of the pad.
      padOpacity:
          widget.mode == StudioMode.draw && skin.family != RetroFamily.nes
          ? 0.45
          : 1,
      picture: widget.live
          ? RepaintBoundary(
              child: ColoredBox(
                color: PadGame.night,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: PadGame.aspect,
                    child: PadGame(
                      pressed: _pressed,
                      green: skin.family == RetroFamily.pocket,
                    ),
                  ),
                ),
              ),
            )
          : null,
      onChanged: widget.live ? (b) => _pressed.value = {...b} : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final radius = StudioPreview.radiusOf(skin.family);
    final glow =
        skin.extras.light ?? (skin.tv ? const Color(0xFF5B3BFF) : skin.shell);
    final screen = RetroPhonePreview.screenOf(skin, _size);
    final parts = widget.mode == StudioMode.parts;
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.38),
            blurRadius: 70,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox.fromSize(
          size: _size,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _pointerDown,
            onPointerMove: _pointerMove,
            onPointerUp: _pointerUp,
            onPointerCancel: _pointerUp,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform(
                  transform: Matrix4.diagonal3Values(_zoom, _zoom, 1)
                    ..setTranslationRaw(_pan.dx, _pan.dy, 0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      IgnorePointer(
                        ignoring: !parts,
                        child: AnimatedBuilder(
                          animation: _drop,
                          builder: (context, _) => _console(_shown),
                        ),
                      ),
                      if (widget.mode == StudioMode.draw)
                        IgnorePointer(
                          child: CustomPaint(
                            painter: StudioGridPainter(
                              _map,
                              screen,
                              padOnly: skin.tv,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: StudioWavePainter(
                      _wave,
                      () => _old,
                      _origin,
                      screen,
                      skin.shell2,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(painter: _RingPainter(_rings(), _flash)),
                ),
                if (widget.mode == StudioMode.stickers)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: StudioStickerPainter(
                        map: _map,
                        sticker: _sticker,
                        handles: _handles(),
                        guide: _guide,
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: TweenAnimationBuilder<Offset>(
                    tween: Tween(end: _tilt),
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, _) =>
                        CustomPaint(painter: StudioGlarePainter(t)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return FittedBox(
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(end: _tilt),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, tilt, _) => AnimatedBuilder(
          animation: Listenable.merge([_spin, _wave]),
          child: body,
          builder: (context, child) {
            final spin = Curves.easeInOutCubic.transform(_spin.value);
            final angle = spin * 2 * math.pi;
            final back = math.cos(angle) < 0;
            final bump = math.sin(_wave.value * math.pi) * 0.018;
            final away = math.sin(spin * math.pi) * 0.14;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..scaleByDouble(1 + bump - away, 1 + bump - away, 1, 1)
                ..rotateX(-tilt.dy * 0.10)
                ..rotateY(tilt.dx * 0.13 + angle),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  child!,
                  if (back)
                    Positioned.fill(
                      child: Transform.flip(
                        flipX: true,
                        child: ClipRRect(
                          borderRadius: radius,
                          child: CustomPaint(painter: StudioBackPainter(skin)),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: StudioSparkPainter(
                          _spin.isAnimating ? _spin : _wave,
                          _sparks,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.rings, this.flash) : super(repaint: flash);
  final List<RRect> rings;
  final Animation<double> flash;

  @override
  void paint(Canvas canvas, Size size) {
    if (!flash.isAnimating) return;
    final t = flash.value;
    final alpha = math.sin(math.min(1, t * 1.15) * math.pi);
    for (final ring in rings) {
      final r = ring.inflate(4 * (1 - Curves.easeOut.transform(t)));
      canvas
        ..drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = Colors.black.withValues(alpha: 0.35 * alpha),
        )
        ..drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.white.withValues(alpha: alpha),
        );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}
