import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_themes.dart';
import '../../models/models.dart';

class PadZone {
  PadZone(this.buttons, this.rect, {this.round = true, this.label});
  final Set<PadButton> buttons;
  final Rect rect;
  final bool round;
  final String? label;
}

double? landscapeSide(Size size) {
  if (size.width <= size.height) return null;
  final unit = math.min(size.height / 5.2, 76.0);
  final squarish = size.width / size.height < 1.75;
  return math.min(unit * 3.7, size.width * (squarish ? 0.25 : 0.22));
}

List<PadZone> layoutPad(
  GameSystem system,
  Size size, {
  required bool landscape,
  OneHand oneHand = OneHand.off,
}) {
  if (oneHand != OneHand.off && !landscape) {
    return _layoutOneHand(system, size, left: oneHand == OneHand.left);
  }
  if (system == GameSystem.n64) return _layoutN64(size, landscape: landscape);
  final zones = <PadZone>[];
  final w = size.width, h = size.height;
  final side = landscape ? landscapeSide(size) : null;
  final unit = landscape
      ? math.min(math.min(h / 5.2, 76.0), side == null ? 76.0 : side / 3.7)
      : math.min(w / 5.6, 78.0);

  final flat = system == GameSystem.nes;
  final face = system.faceButtons;
  late final Offset dCenter, fCenter;
  late final double d, r;
  late final List<Offset> spots;
  if (landscape) {
    dCenter = Offset(unit * 1.9, h - unit * 2.0);
    d = unit * 0.95;
    fCenter = Offset(w - unit * 1.9, h - unit * 2.0);
    r = unit * (flat ? 0.62 : 0.72);
    final gap = unit * 0.9;
    spots = _faceSpots(face.length, flat, fCenter, unit, gap);
  } else {
    final p = _portraitDeck(system, size, unit);
    dCenter = p.dCenter;
    d = p.d;
    fCenter = p.fCenter;
    r = p.r;
    spots = p.spots;
  }

  _addDpad(zones, dCenter, d);

  for (var i = 0; i < face.length; i++) {
    zones.add(PadZone({face[i]}, Rect.fromCircle(center: spots[i], radius: r)));
  }
  if (system == GameSystem.gba) {
    zones.add(
      PadZone(
        {PadButton.a, PadButton.b},
        Rect.fromCircle(center: fCenter, radius: r * 0.45),
        label: 'AB',
      ),
    );
  }

  if (system.hasShoulders) {
    final sw = unit * 1.7, sh = unit * 0.55;
    final top = landscape ? 12.0 : 10.0;
    zones
      ..add(
        PadZone({PadButton.l}, Rect.fromLTWH(12, top, sw, sh), round: false),
      )
      ..add(
        PadZone(
          {PadButton.r},
          Rect.fromLTWH(w - sw - 12, top, sw, sh),
          round: false,
        ),
      );
  }

  final pillW = unit * 0.95, pillH = unit * 0.38;
  final mid = w / 2;
  final shoulderBottom = system.hasShoulders ? 12 + unit * 0.55 : 0.0;
  final colY = math.max(h - unit * 4.2, shoulderBottom + pillH * 2.6);
  final menuY = shoulderBottom + 12 + pillH;
  final pillY = landscape ? colY : h * 0.83;
  final selectAt = landscape
      ? Offset(dCenter.dx, pillY)
      : Offset(mid - pillW * 0.62, pillY);
  final startAt = landscape
      ? Offset(fCenter.dx, pillY)
      : Offset(mid + pillW * 0.62, pillY);
  zones
    ..add(
      PadZone(
        {PadButton.select},
        Rect.fromCenter(center: selectAt, width: pillW, height: pillH),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.start},
        Rect.fromCenter(center: startAt, width: pillW, height: pillH),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.menu},
        landscape
            ? Rect.fromCenter(
                center: Offset(dCenter.dx, menuY),
                width: pillW,
                height: pillH,
              )
            : Rect.fromCenter(
                center: Offset(mid, h * 0.08),
                width: pillW * 1.1,
                height: pillH,
              ),
        round: false,
      ),
    );
  return zones;
}

List<Offset> _faceSpots(int n, bool flat, Offset c, double unit, double gap) {
  switch (n) {
    case 2 when flat:
      return [
        c.translate(-unit * 0.75, unit * 0.1),
        c.translate(unit * 0.75, unit * 0.1),
      ];
    case 2:
      return [
        c.translate(-unit * 0.55, unit * 0.42),
        c.translate(unit * 0.55, -unit * 0.42),
      ];
    case 3:
      return [
        c.translate(-gap * 1.05, unit * 0.45),
        c,
        c.translate(gap * 1.05, -unit * 0.45),
      ];
    default:
      return [
        c.translate(-gap, 0),
        c.translate(0, -gap),
        c.translate(0, gap),
        c.translate(gap, 0),
      ];
  }
}

({Offset dCenter, double d, Offset fCenter, double r, List<Offset> spots})
_portraitDeck(GameSystem system, Size size, double unit) {
  const edge = 16.0, gutter = 14.0, minGap = _minGap;
  final w = size.width, h = size.height;
  final flat = system == GameSystem.nes;
  final n = system.faceButtons.length;
  final share = n == 3 ? 0.46 : 0.5;
  final room = w - 2 * edge - gutter;
  final leftW = room * share, rightW = room - leftW;

  final d = math.min(unit * 0.8, leftW / 3.5);

  late final double r;
  late final List<Offset> rel;
  switch (n) {
    case 2 when flat:
      r = math.min(unit * 0.6, (rightW - minGap) / 4.32);
      final s = r * 1.08 + minGap / 2;
      rel = [Offset(-s, 0), Offset(s, 0)];
    case 2:
      r = math.min(unit * 0.66, (rightW - 1.64 * minGap / 2) / 3.76);
      final k = (2 * r + minGap) / 2.44;
      rel = [Offset(-k, k * 0.7), Offset(k, -k * 0.7)];
    case 3:
      r = math.min(unit * 0.56, (rightW - 6 - 2 * minGap / 1.28) / 5.125);
      final sx = (2 * r + 6 + minGap) / 1.28;
      rel = [Offset(-sx, sx * 0.8), Offset.zero, Offset(sx, -sx * 0.8)];
    default:
      r = math.min(unit * 0.56, (rightW / 2.16 - minGap / 1.414) / 2.414);
      final g = (2 * r + minGap) / 1.414;
      rel = [Offset(-g, 0), Offset(0, -g), Offset(0, g), Offset(g, 0)];
  }

  final top = system.hasShoulders ? 10 + unit * 0.55 + 10 : 12.0;
  final bottom = h * 0.83 - unit * 0.19 - 12;
  final faceReach = rel.map((o) => o.dy.abs()).reduce(math.max) + r * 1.12;
  final dReach = d * 1.72;
  final reach = math.max(faceReach, dReach);
  final lo = top + reach;
  final cy = math.max(lo, math.min(h * 0.42, bottom - reach));

  final dCenter = Offset(edge + leftW / 2, cy);
  final fCenter = Offset(w - edge - rightW / 2, cy);
  return (
    dCenter: dCenter,
    d: d,
    fCenter: fCenter,
    r: r,
    spots: [for (final o in rel) fCenter + o],
  );
}

const _minGap = 10.0;

void _addDpad(List<PadZone> zones, Offset center, double d) {
  zones
    ..add(
      PadZone(
        {PadButton.up},
        Rect.fromCenter(center: center.translate(0, -d), width: d, height: d),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.down},
        Rect.fromCenter(center: center.translate(0, d), width: d, height: d),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.left},
        Rect.fromCenter(center: center.translate(-d, 0), width: d, height: d),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.right},
        Rect.fromCenter(center: center.translate(d, 0), width: d, height: d),
        round: false,
      ),
    );
  for (final (dx, dy, bs) in [
    (-1.0, -1.0, {PadButton.up, PadButton.left}),
    (1.0, -1.0, {PadButton.up, PadButton.right}),
    (-1.0, 1.0, {PadButton.down, PadButton.left}),
    (1.0, 1.0, {PadButton.down, PadButton.right}),
  ]) {
    zones.add(
      PadZone(
        bs,
        Rect.fromCenter(
          center: center.translate(dx * d, dy * d),
          width: d,
          height: d,
        ),
        round: false,
        label: 'diag',
      ),
    );
  }
}

/// Every button within reach of one thumb: the D-pad over the other buttons,
/// Start and Select next to them.
List<PadZone> _layoutOneHand(
  GameSystem system,
  Size size, {
  required bool left,
}) {
  if (system == GameSystem.n64) {
    // Too many buttons for one column, so the usual layout comes closer.
    final narrow = Size(size.width * 0.8, size.height);
    final shift = left ? 0.0 : size.width * 0.2;
    return [
      for (final z in _layoutN64(narrow, landscape: false))
        PadZone(
          z.buttons,
          z.rect.shift(Offset(shift, 0)),
          round: z.round,
          label: z.label,
        ),
    ];
  }
  final w = size.width, h = size.height;
  final face = system.faceButtons;
  final flat = system == GameSystem.nes;
  // In units: the radius of a button, and how far the group reaches.
  const r = 0.56, gap = 0.14;
  final List<Offset> rel = switch (face.length) {
    2 when flat => const [Offset(-r - gap / 2, 0), Offset(r + gap / 2, 0)],
    2 => const [Offset(-0.62, 0.3), Offset(0.62, -0.3)],
    3 => const [Offset(-1.2, 0.3), Offset.zero, Offset(1.2, -0.3)],
    _ => const [
      Offset(-0.92, 0),
      Offset(0, -0.92),
      Offset(0, 0.92),
      Offset(0.92, 0),
    ],
  };
  double reach(double Function(Offset) of) =>
      rel.map((o) => of(o).abs()).reduce(math.max) + r;
  final faceX = reach((o) => o.dx), faceY = reach((o) => o.dy);
  const cell = 0.78;
  final shoulders = system.hasShoulders ? 0.55 + 0.22 : 0.0;
  final tall = shoulders + 3 * cell + 0.3 + 2 * faceY;
  final wide = math.max(3 * cell, 2 * faceX);
  final unit = math.min(
    math.min((h - 34) / tall, 78.0),
    // Leaves room for the column with Menu, Start and Select.
    (w - 104) / wide,
  );
  final x = left ? 16 + wide * unit / 2 : w - 16 - wide * unit / 2;
  final zones = <PadZone>[];
  var y = math.max(12.0, (h - 22 - tall * unit) / 2);
  if (system.hasShoulders) {
    final sw = wide * unit / 2 - 6, sh = unit * 0.55;
    zones
      ..add(
        PadZone(
          {PadButton.l},
          Rect.fromLTWH(x - sw - 6, y, sw, sh),
          round: false,
        ),
      )
      ..add(
        PadZone({PadButton.r}, Rect.fromLTWH(x + 6, y, sw, sh), round: false),
      );
    y += shoulders * unit;
  }
  _addDpad(zones, Offset(x, y + 1.5 * cell * unit), cell * unit);
  y += (3 * cell + 0.3 + faceY) * unit;
  for (final (i, b) in face.indexed) {
    zones.add(
      PadZone(
        {b},
        Rect.fromCircle(center: Offset(x, y) + rel[i] * unit, radius: r * unit),
      ),
    );
  }
  final side = left ? w - 46 : 46.0;
  for (final (i, b) in const [
    PadButton.menu,
    PadButton.select,
    PadButton.start,
  ].indexed) {
    zones.add(
      PadZone(
        {b},
        Rect.fromCenter(
          center: Offset(side, h * (0.2 + i * 0.22)),
          width: 64,
          height: 30,
        ),
        round: false,
      ),
    );
  }
  return zones;
}

List<PadZone> _layoutN64(Size size, {required bool landscape}) {
  final zones = <PadZone>[];
  final w = size.width, h = size.height;
  final side = landscape ? landscapeSide(size) : null;
  final unit = landscape
      ? math.min(math.min(h / 5.6, 72.0), side == null ? 72.0 : side / 3.5)
      : math.min(w / 5.8, 76.0);
  final stick = landscape
      ? Offset(unit * 1.6, h - unit * 1.75)
      : Offset(unit * 1.75, h * 0.40);
  final dpad = landscape
      ? stick.translate(0, -unit * 2.3)
      : stick.translate(0, unit * 2.3);
  zones.add(
    PadZone(
      const {},
      Rect.fromCircle(center: stick, radius: unit * 1.05),
      label: 'stick',
    ),
  );
  _addDpad(zones, dpad, unit * 0.52);

  final cCenter = landscape
      ? Offset(w - unit * 1.35, h - unit * 3.1)
      : Offset(w - unit * 1.3, h * 0.33);
  final cGap = unit * 0.62, cR = unit * 0.3;
  for (final (b, dx, dy) in [
    (PadButton.cUp, 0.0, -1.0),
    (PadButton.cDown, 0.0, 1.0),
    (PadButton.cLeft, -1.0, 0.0),
    (PadButton.cRight, 1.0, 0.0),
  ]) {
    zones.add(
      PadZone(
        {b},
        Rect.fromCircle(
          center: cCenter.translate(dx * cGap, dy * cGap),
          radius: cR,
        ),
        label: 'C',
      ),
    );
  }
  final a = landscape
      ? Offset(w - unit * 1.1, h - unit * 1.15)
      : Offset(w - unit * 1.6, h * 0.62);
  final b = landscape
      ? Offset(w - unit * 2.25, h - unit * 1.6)
      : Offset(w - unit * 2.75, h * 0.72);
  zones
    ..add(
      PadZone({PadButton.a}, Rect.fromCircle(center: a, radius: unit * 0.6)),
    )
    ..add(
      PadZone({PadButton.b}, Rect.fromCircle(center: b, radius: unit * 0.48)),
    );

  final sw = unit * 1.05, sh = unit * 0.52;
  final top = landscape ? 12.0 : 10.0;
  zones
    ..add(PadZone({PadButton.l}, Rect.fromLTWH(12, top, sw, sh), round: false))
    ..add(
      PadZone(
        {PadButton.z},
        Rect.fromLTWH(20 + sw, top, sw * 0.75, sh),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.r},
        Rect.fromLTWH(w - sw - 12, top, sw, sh),
        round: false,
      ),
    );

  final pillW = unit * 0.95, pillH = unit * 0.38, mid = w / 2;
  zones
    ..add(
      PadZone(
        {PadButton.start},
        Rect.fromCenter(
          center: landscape
              ? Offset(mid, h - pillH - 14)
              : Offset(mid, h * 0.20),
          width: pillW,
          height: pillH,
        ),
        round: false,
      ),
    )
    ..add(
      PadZone(
        {PadButton.menu},
        landscape
            ? Rect.fromCenter(
                center: Offset(mid, 26),
                width: pillW,
                height: pillH,
              )
            : Rect.fromCenter(
                center: Offset(mid, h * 0.08),
                width: pillW * 1.1,
                height: pillH,
              ),
        round: false,
      ),
    );
  return zones;
}

class ControllerPad extends StatefulWidget {
  const ControllerPad({
    super.key,
    required this.system,
    required this.landscape,
    required this.opacity,
    required this.haptics,
    required this.onChanged,
    required this.onMenuDown,
    required this.onMenuUp,
    this.latched = const {},
    this.highlightLatched = false,
    this.theme = 'Neon',
    this.onStick,
    this.stickHaptics = false,
    this.oneHand = OneHand.off,
    this.skin,
  });

  /// Drawn instead of [theme]: a skin that is not saved yet.
  final RetroSkin? skin;

  final OneHand oneHand;

  final bool stickHaptics;

  final void Function(double x, double y)? onStick;

  final String theme;
  final GameSystem system;
  final bool landscape;
  final double opacity;
  final bool haptics;
  final ValueChanged<Set<PadButton>> onChanged;
  final VoidCallback onMenuDown;
  final VoidCallback onMenuUp;
  final Set<PadButton> latched;
  final bool highlightLatched;

  @override
  State<ControllerPad> createState() => _ControllerPadState();
}

class _ControllerPadState extends State<ControllerPad>
    with SingleTickerProviderStateMixin {
  final Map<int, Set<PadButton>> _byPointer = {};

  Map<PadButton, double> _depth = const {};
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  Set<PadButton> get _targets => {
    ..._pressed,
    if (widget.highlightLatched) ...widget.latched,
  };

  void _animate() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : (now - _last).inMicroseconds / 1e6;
    _last = now;
    final targets = _targets;
    final next = <PadButton, double>{};
    var moving = false;
    for (final b in {..._depth.keys, ...targets}) {
      final goal = targets.contains(b) ? 1.0 : 0.0;
      var v = _depth[b] ?? 0;
      final tau = goal > v ? 0.016 : 0.05;
      v += (goal - v) * (1 - math.exp(-dt / tau));
      if ((goal - v).abs() < 0.01) {
        v = goal;
      } else {
        moving = true;
      }
      if (v > 0) next[b] = v;
    }
    setState(() => _depth = next);
    if (!moving) _ticker.stop();
  }

  @override
  void didUpdateWidget(ControllerPad old) {
    super.didUpdateWidget(old);
    if (old.latched != widget.latched ||
        old.highlightLatched != widget.highlightLatched) {
      _animate();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  List<PadZone> _zones = [];
  int? _stickPointer;
  Offset _stick = Offset.zero;

  PadZone? get _stickZone =>
      _zones.where((z) => z.label == 'stick').firstOrNull;

  void _down(int pointer, Offset p) {
    final zone = _stickZone;
    if (zone != null &&
        _stickPointer == null &&
        (p - zone.rect.center).distance <= zone.rect.width / 2) {
      _stickPointer = pointer;
      if (widget.stickHaptics) HapticFeedback.selectionClick();
      _moveStick(p);
      return;
    }
    _update(pointer, p);
  }

  void _moveStick(Offset p) {
    final zone = _stickZone;
    if (zone == null) return;
    var v = (p - zone.rect.center) / (zone.rect.width / 2 * 0.75);
    if (v.distance > 1) v = v / v.distance;
    if (widget.stickHaptics && v.distance >= 0.98 && _stick.distance < 0.98) {
      HapticFeedback.selectionClick();
    }
    setState(() => _stick = v);
    widget.onStick?.call(v.dx, v.dy);
  }

  Set<PadButton> get _pressed => {for (final s in _byPointer.values) ...s};

  Set<PadButton> _hit(Offset p) {
    for (final z in _zones.where((z) => z.label != 'diag')) {
      if (z.round
          ? (p - z.rect.center).distance <= z.rect.width / 2
          : z.rect.inflate(4).contains(p)) {
        return z.buttons;
      }
    }
    for (final z in _zones.where((z) => z.label == 'diag')) {
      if (z.rect.contains(p)) return z.buttons;
    }
    return {};
  }

  void _update(int pointer, Offset p) {
    if (pointer == _stickPointer) return _moveStick(p);
    final before = _pressed;
    final hit = _hit(p);
    final wasMenu = _byPointer[pointer]?.contains(PadButton.menu) ?? false;
    if (wasMenu) return;
    if (hit.contains(PadButton.menu)) {
      _byPointer[pointer] = {PadButton.menu};
      widget.onMenuDown();
    } else {
      _byPointer[pointer] = hit;
    }
    final after = _pressed;
    if (!_setEq(before, after)) {
      if (widget.haptics && after.difference(before).isNotEmpty) {
        HapticFeedback.lightImpact();
      }
      widget.onChanged(after..remove(PadButton.menu));
      setState(() {});
      _animate();
    }
  }

  void _release(int pointer) {
    if (pointer == _stickPointer) {
      _stickPointer = null;
      setState(() => _stick = Offset.zero);
      widget.onStick?.call(0, 0);
      return;
    }
    final wasMenu = _byPointer[pointer]?.contains(PadButton.menu) ?? false;
    _byPointer.remove(pointer);
    if (wasMenu) widget.onMenuUp();
    widget.onChanged(_pressed..remove(PadButton.menu));
    setState(() {});
    _animate();
  }

  static bool _setEq(Set a, Set b) => a.length == b.length && a.containsAll(b);

  @override
  Widget build(BuildContext context) {
    final retro = widget.skin ?? RetroSkin.byId(widget.theme);
    return LayoutBuilder(
      builder: (context, c) {
        _zones = layoutPad(
          widget.system,
          c.biggest,
          landscape: widget.landscape,
          oneHand: widget.oneHand,
        );
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => _down(e.pointer, e.localPosition),
          onPointerMove: (e) => _update(e.pointer, e.localPosition),
          onPointerUp: (e) => _release(e.pointer),
          onPointerCancel: (e) => _release(e.pointer),
          child: RepaintBoundary(
            child: CustomPaint(
              size: c.biggest,
              painter: retro != null
                  ? RetroPadPainter(
                      skin: retro,
                      zones: _zones,
                      pressed: _pressed,
                      latched: widget.highlightLatched
                          ? widget.latched
                          : const {},
                      landscape: widget.landscape,
                      stick: _stick,
                      depth: _depth,
                    )
                  : _PadPainter(
                      zones: _zones,
                      system: widget.system,
                      pressed: _pressed,
                      latched: widget.highlightLatched
                          ? widget.latched
                          : const {},
                      opacity: widget.landscape ? widget.opacity : 1,
                      landscape: widget.landscape,
                      theme: widget.theme,
                      stick: _stick,
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter({
    required this.zones,
    required this.system,
    required this.pressed,
    required this.latched,
    required this.opacity,
    required this.landscape,
    required this.theme,
    this.stick = Offset.zero,
  });

  final Offset stick;
  final String theme;
  late final SkinTheme _skin = SkinTheme.byName(theme);
  final List<PadZone> zones;
  final GameSystem system;
  final Set<PadButton> pressed;
  final Set<PadButton> latched;
  final double opacity;
  final bool landscape;

  @override
  void paint(Canvas canvas, Size size) {
    if (!landscape) _drawDeck(canvas, size);

    final dpad = zones.where(
      (z) =>
          z.label != 'diag' &&
          z.buttons.length == 1 &&
          {
            PadButton.up,
            PadButton.down,
            PadButton.left,
            PadButton.right,
          }.contains(z.buttons.first),
    );
    _drawDpad(canvas, dpad.toList());

    for (final z in zones) {
      if (z.label == 'diag') continue;
      if (z.label == 'stick') {
        _drawStick(canvas, z);
        continue;
      }
      final b = z.buttons.first;
      if ({
            PadButton.up,
            PadButton.down,
            PadButton.left,
            PadButton.right,
          }.contains(b) &&
          z.buttons.length == 1) {
        continue;
      }
      final on =
          z.buttons.every(pressed.contains) ||
          z.buttons.every(latched.contains);
      if (z.round) {
        _drawRoundButton(canvas, z, on);
      } else {
        _drawPill(canvas, z, on);
      }
    }
  }

  void _drawDeck(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final deck = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.circular(36),
      topRight: const Radius.circular(36),
    );
    final body = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: _skin.body.length == 1
          ? [_skin.body.first, _skin.body.first]
          : _skin.body,
    );
    canvas.drawRRect(deck, Paint()..shader = body.createShader(rect));
    canvas.drawRRect(
      deck,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.35),
          radius: 1.1,
          colors: [
            _skin.accent.withValues(alpha: _skin.glow),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
    canvas.drawRRect(
      deck,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _skin.accent.withValues(alpha: 0.8),
            _skin.accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.25],
        ).createShader(rect),
    );
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.10);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 6; x++) {
        if ((x + y).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(
              size.width - 70 + x * 7.0,
              size.height * 0.9 + y * 7.0,
              3,
              3,
            ),
            dot,
          );
        }
      }
    }
    _text(
      canvas,
      'RETROVA',
      Offset(size.width / 2, size.height * 0.93),
      10,
      Colors.white.withValues(alpha: 0.30),
      spacing: 6,
    );
  }

  Paint _neonStroke(double alpha, {double width = 1.4}) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = _skin.accent.withValues(alpha: alpha * opacity);

  void _drawDpad(Canvas canvas, List<PadZone> arms) {
    if (arms.length < 4) return;
    final up = arms.firstWhere((z) => z.buttons.contains(PadButton.up)).rect;
    final down = arms
        .firstWhere((z) => z.buttons.contains(PadButton.down))
        .rect;
    final left = arms
        .firstWhere((z) => z.buttons.contains(PadButton.left))
        .rect;
    final right = arms
        .firstWhere((z) => z.buttons.contains(PadButton.right))
        .rect;
    final center = up.center.translate(0, up.height);
    final arm = up.width * 0.86;
    final radius = Radius.circular(arm * 0.28);
    final vertical = Rect.fromCenter(
      center: center,
      width: arm,
      height: down.bottom - up.top,
    );
    final horizontal = Rect.fromCenter(
      center: center,
      width: right.right - left.left,
      height: arm,
    );
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(vertical, radius)),
      Path()..addRRect(RRect.fromRectAndRadius(horizontal, radius)),
    );
    canvas.drawPath(
      path,
      Paint()..color = Colors.white.withValues(alpha: 0.06 * opacity),
    );
    canvas.drawPath(path, _neonStroke(0.55));

    final dirs = {
      PadButton.up: up,
      PadButton.down: down,
      PadButton.left: left,
      PadButton.right: right,
    };
    dirs.forEach((b, r) {
      final on = pressed.contains(b) || latched.contains(b);
      final c = r.center;
      final v = c - center;
      final dir = v / v.distance;
      final perp = Offset(-dir.dy, dir.dx);
      if (on) {
        final glowRect = Rect.fromCenter(
          center: center + dir * arm * 0.95,
          width: arm * 0.9,
          height: arm * 0.9,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(glowRect, radius),
          Paint()
            ..color = _skin.accent.withValues(alpha: 0.55 * opacity)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
      final tip = c + dir * 6;
      final tri = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo((c - dir * 4 + perp * 6).dx, (c - dir * 4 + perp * 6).dy)
        ..lineTo((c - dir * 4 - perp * 6).dx, (c - dir * 4 - perp * 6).dy)
        ..close();
      canvas.drawPath(
        tri,
        Paint()
          ..color = Colors.white.withValues(alpha: (on ? 1 : 0.45) * opacity),
      );
    });
  }

  void _drawStick(Canvas canvas, PadZone z) {
    final c = z.rect.center;
    final base = z.rect.width / 2 * 0.82;
    canvas.drawCircle(
      c,
      base,
      Paint()..color = Colors.white.withValues(alpha: 0.05 * opacity),
    );
    canvas.drawCircle(c, base, _neonStroke(0.45));
    final gate = Path();
    for (var i = 0; i < 8; i++) {
      final a = math.pi / 8 + i * math.pi / 4;
      final p = c + Offset(math.cos(a), math.sin(a)) * base * 0.62;
      i == 0 ? gate.moveTo(p.dx, p.dy) : gate.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(gate..close(), _neonStroke(0.25, width: 1));
    final knob = c + stick * base * 0.62;
    final r = base * 0.5;
    final active = stick != Offset.zero;
    if (active) {
      canvas.drawCircle(
        knob,
        r + 4,
        Paint()
          ..color = _skin.accent.withValues(alpha: 0.5 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    canvas.drawCircle(
      knob,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [
            Colors.white.withValues(alpha: 0.28 * opacity),
            Colors.white.withValues(alpha: 0.08 * opacity),
          ],
        ).createShader(Rect.fromCircle(center: knob, radius: r)),
    );
    canvas.drawCircle(knob, r, _neonStroke(active ? 0.9 : 0.6));
  }

  static const _cYellow = Color(0xFFFFD54A);

  void _drawRoundButton(Canvas canvas, PadZone z, bool on) {
    final c = z.rect.center;
    final combo = z.label == 'AB';
    final isC = z.label == 'C';
    final r = z.rect.width / 2 * (combo ? 1 : 0.9);
    final accent = combo
        ? OrbitColors.spark
        : isC
        ? _cYellow
        : _skin.accent;
    if (on) {
      canvas.drawCircle(
        c,
        r + 4,
        Paint()
          ..color = accent.withValues(alpha: 0.6 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: opacity),
              _skin.accentDeep.withValues(alpha: opacity),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    } else {
      canvas.drawCircle(
        c,
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.06 * opacity),
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 2),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.25 * opacity),
      );
    }
    canvas.drawCircle(
      c,
      r,
      combo || isC
          ? (Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = accent.withValues(alpha: 0.7 * opacity))
          : _neonStroke(on ? 0.9 : 0.6),
    );
    _text(
      canvas,
      isC ? z.buttons.first.label : z.label ?? z.buttons.first.label,
      c,
      combo ? math.min(11, r * 0.75) : r * (isC ? 0.7 : 0.52),
      Colors.white.withValues(alpha: (on ? 1 : 0.85) * opacity),
    );
  }

  void _drawPill(Canvas canvas, PadZone z, bool on) {
    final rr = RRect.fromRectAndRadius(
      z.rect,
      Radius.circular(z.rect.height / 2),
    );
    final isMenu = z.buttons.contains(PadButton.menu);
    if (on) {
      canvas.drawRRect(
        rr,
        Paint()..color = _skin.accent.withValues(alpha: 0.75 * opacity),
      );
    } else {
      canvas.drawRRect(
        rr,
        Paint()
          ..color = Colors.white.withValues(
            alpha: (isMenu ? 0.10 : 0.06) * opacity,
          ),
      );
    }
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (isMenu ? _skin.accent : Colors.white).withValues(
          alpha: (isMenu ? 0.6 : 0.22) * opacity,
        ),
    );
    _text(
      canvas,
      z.buttons.first.label,
      z.rect.center,
      math.min(11, z.rect.height * 0.4),
      Colors.white.withValues(alpha: 0.8 * opacity),
      spacing: 1.5,
    );
  }

  void _text(
    Canvas canvas,
    String s,
    Offset center,
    double size,
    Color color, {
    double spacing = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w700,
          letterSpacing: spacing,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _PadPainter old) =>
      old.pressed.length != pressed.length ||
      !old.pressed.containsAll(pressed) ||
      old.latched.length != latched.length ||
      old.opacity != opacity ||
      old.theme != theme ||
      old.stick != stick ||
      old.zones.length != zones.length;
}
