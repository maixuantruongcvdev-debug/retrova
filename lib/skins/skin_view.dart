import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../ui/game/screen_filter.dart';
import 'controller_skin.dart';
import 'skin_store.dart';

class SkinLayout {
  SkinLayout(this.skinRect, this.scale);
  final Rect skinRect;
  final double scale;

  Rect map(Rect r) => Rect.fromLTWH(
    skinRect.left + r.left * scale,
    skinRect.top + r.top * scale,
    r.width * scale,
    r.height * scale,
  );

  static SkinLayout of(
    SkinRepresentation rep,
    Size screen, {
    required bool landscape,
  }) {
    final m = rep.mappingSize;
    var scale = screen.width / m.width;
    if (landscape || m.height * scale > screen.height) {
      scale = math.min(screen.width / m.width, screen.height / m.height);
    }
    final size = m * scale;
    final left = (screen.width - size.width) / 2;
    final top = landscape
        ? (screen.height - size.height) / 2
        : screen.height - size.height;
    return SkinLayout(Rect.fromLTWH(left, top, size.width, size.height), scale);
  }
}

class SkinView extends StatefulWidget {
  const SkinView({
    super.key,
    required this.skin,
    required this.landscape,
    required this.frame,
    required this.aspect,
    required this.opacity,
    required this.haptics,
    required this.onChanged,
    required this.onMenuDown,
    required this.onMenuUp,
    this.onStick,
    this.onTouch,
    this.onAction,
    this.screenOverlay,
    this.stickHaptics = false,
    this.filter = 'Off',
    this.debug = false,
    this.reverseScreens = false,
    this.large = false,
  });

  final bool large;

  final String filter;
  final bool debug;
  final bool reverseScreens;

  final bool stickHaptics;

  final ControllerSkin skin;
  final bool landscape;
  final ui.Image? frame;

  final double aspect;
  final double opacity;
  final bool haptics;
  final ValueChanged<Set<PadButton>> onChanged;
  final VoidCallback onMenuDown;
  final VoidCallback onMenuUp;
  final void Function(double x, double y)? onStick;

  final void Function(double x, double y, bool down)? onTouch;

  final void Function(String action, bool down)? onAction;

  final Widget? screenOverlay;

  @override
  State<SkinView> createState() => _SkinViewState();
}

class _SkinViewState extends State<SkinView> {
  final Map<int, List<String>> _byPointer = {};
  int? _stickPointer, _touchPointer;
  SkinItem? _stickItem, _touchItem;
  Offset _stick = Offset.zero;
  SkinLayout? _layout;
  SkinRepresentation get _rep => widget.skin.forOrientation(
    landscape: widget.landscape,
    large: widget.large,
  )!;

  Set<String> get _pressed => {for (final l in _byPointer.values) ...l};

  SkinItem? _itemAt(Offset skinPoint) {
    for (final item in _rep.items.reversed) {
      if (item.hitFrame.contains(skinPoint)) return item;
    }
    return null;
  }

  void _down(PointerDownEvent e) {
    final layout = _layout;
    if (layout == null) return;
    final p = e.localPosition / layout.scale;
    final item = _itemAt(p);
    if (item?.kind == SkinItemKind.thumbstick && _stickPointer == null) {
      _stickPointer = e.pointer;
      _stickItem = item;
      if (widget.stickHaptics) HapticFeedback.selectionClick();
      return _moveStick(p);
    }
    if (item?.kind == SkinItemKind.touchScreen && _touchPointer == null) {
      _touchPointer = e.pointer;
      _touchItem = item;
      return _sendTouch(p, true);
    }
    _press(e.pointer, p);
  }

  void _move(PointerMoveEvent e) {
    final layout = _layout;
    if (layout == null) return;
    final p = e.localPosition / layout.scale;
    if (e.pointer == _stickPointer) return _moveStick(p);
    if (e.pointer == _touchPointer) return _sendTouch(p, true);
    if (_byPointer.containsKey(e.pointer) &&
        !(_byPointer[e.pointer]!.contains('menu'))) {
      _press(e.pointer, p);
    }
  }

  void _up(PointerEvent e) {
    if (e.pointer == _stickPointer) {
      _stickPointer = null;
      setState(() => _stick = Offset.zero);
      widget.onStick?.call(0, 0);
      return;
    }
    if (e.pointer == _touchPointer) {
      _touchPointer = null;
      return widget.onTouch?.call(0, 0, false);
    }
    final before = _pressed;
    final mine = _byPointer.remove(e.pointer) ?? const [];
    if (mine.contains('menu')) widget.onMenuUp();
    _emit(before);
  }

  void _press(int pointer, Offset p) {
    final before = _pressed;
    final item = _itemAt(p);
    final inputs = item == null ? const <String>[] : item.inputsAt(p);
    if (inputs.contains('menu') && !before.contains('menu')) {
      widget.onMenuDown();
    }
    _byPointer[pointer] = inputs;
    _emit(before);
  }

  void _emit(Set<String> before) {
    final after = _pressed;
    if (after.length == before.length && after.containsAll(before)) return;
    if (widget.haptics && after.difference(before).isNotEmpty) {
      HapticFeedback.lightImpact();
    }
    for (final a in after.difference(before)) {
      if (padButtonForInput(a) == null) widget.onAction?.call(a, true);
    }
    for (final a in before.difference(after)) {
      if (padButtonForInput(a) == null) widget.onAction?.call(a, false);
    }
    widget.onChanged({
      for (final a in after)
        if (padButtonForInput(a) case final b? when b != PadButton.menu) b,
    });
    setState(() {});
  }

  void _moveStick(Offset p) {
    final f = _stickItem!.frame;
    var v = Offset(
      (p.dx - f.center.dx) / (f.width / 2),
      (p.dy - f.center.dy) / (f.height / 2),
    );
    if (v.distance > 1) v = v / v.distance;
    setState(() => _stick = v);
    widget.onStick?.call(v.dx, v.dy);
  }

  void _sendTouch(Offset p, bool down) {
    final f = _touchItem!.frame;
    final nx = ((p.dx - f.left) / f.width).clamp(0.0, 1.0);
    final ny = ((p.dy - f.top) / f.height).clamp(0.0, 1.0);
    final frame = widget.frame;
    final screen = _rep.screens
        .where(
          (s) =>
              s.input != null &&
              frame != null &&
              s.input!.top >= frame.height / 2,
        )
        .firstOrNull;
    if (screen != null && frame != null) {
      final r = screen.input!;
      widget.onTouch?.call(
        (r.left + nx * r.width) / frame.width,
        (r.top + ny * r.height) / frame.height,
        down,
      );
    } else {
      widget.onTouch?.call(nx, 0.5 + ny * 0.5, down);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final rep = _rep;
        final layout = _layout = SkinLayout.of(
          rep,
          c.biggest,
          landscape: widget.landscape,
        );
        final top = MediaQuery.paddingOf(context).top;
        final screens = <Widget>[];
        if (rep.screens.isEmpty) {
          final area = widget.landscape
              ? Offset.zero & c.biggest
              : Rect.fromLTRB(
                  0,
                  top,
                  c.maxWidth,
                  math.max(top + 1, layout.skinRect.top),
                );
          screens.add(
            Positioned.fromRect(
              rect: area,
              child: Align(
                alignment: widget.landscape
                    ? Alignment.center
                    : Alignment.topCenter,
                child: AspectRatio(
                  aspectRatio: widget.aspect,
                  child: _Picture(frame: widget.frame, filter: widget.filter),
                ),
              ),
            ),
          );
        } else {
          final inputs = [for (final s in rep.screens) s.input];
          if (widget.reverseScreens && inputs.length == 2) {
            inputs.setAll(0, inputs.reversed.toList());
          }
          for (var i = 0; i < rep.screens.length; i++) {
            screens.add(
              Positioned.fromRect(
                rect: layout.map(rep.screens[i].output),
                child: _Picture(
                  frame: widget.frame,
                  source: inputs[i],
                  filter: widget.filter,
                ),
              ),
            );
          }
        }
        final art = Image.file(
          File(SkinStore.imagePath(widget.skin, rep.image)),
          fit: BoxFit.fill,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        );
        final stickItem = rep.items
            .where((i) => i.kind == SkinItemKind.thumbstick)
            .firstOrNull;
        final pressed = _pressed;
        bool isDown(SkinItem i) =>
            (i.kind == SkinItemKind.buttons || i.kind == SkinItemKind.dpad) &&
            i.inputs.any(pressed.contains);
        final pressedArt = _file(rep.pressedImage);
        final downItems = [
          for (final i in rep.items)
            if (i.assetImage == null && isDown(i)) i,
        ];
        return Stack(
          children: [
            ...screens,
            if (widget.screenOverlay != null)
              Positioned.fill(child: widget.screenOverlay!),
            Positioned.fromRect(
              rect: layout.skinRect,
              child: IgnorePointer(
                child: Opacity(
                  opacity: rep.translucent ? widget.opacity : 1,
                  child: art,
                ),
              ),
            ),
            if (pressedArt != null && downItems.isNotEmpty)
              Positioned.fromRect(
                rect: layout.skinRect,
                child: IgnorePointer(
                  child: ClipPath(
                    clipper: _RectsClipper([
                      for (final i in downItems)
                        layout.map(i.frame).shift(-layout.skinRect.topLeft),
                    ]),
                    child: Opacity(
                      opacity: rep.translucent ? widget.opacity : 1,
                      child: Image.file(
                        pressedArt,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                ),
              ),
            for (final item in rep.items)
              if (item.assetImage != null)
                _itemArt(layout, rep, item, isDown(item), pressed),
            if (stickItem?.thumbstickImage != null) _thumb(layout, stickItem!),
            if (widget.debug)
              for (final item in rep.items)
                Positioned.fromRect(
                  rect: layout.map(item.frame),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x33FF2D55),
                        border: Border.all(color: const Color(0xFFFF2D55)),
                      ),
                    ),
                  ),
                ),
            Positioned.fromRect(
              rect: layout.skinRect,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        );
      },
    );
  }

  final Map<String, File?> _files = {};

  @override
  void didUpdateWidget(SkinView old) {
    super.didUpdateWidget(old);
    if (old.skin != widget.skin) _files.clear();
  }

  File? _file(String name) => _files.putIfAbsent(name, () {
    final f = File(SkinStore.imagePath(widget.skin, name));
    return f.existsSync() ? f : null;
  });

  Widget _itemArt(
    SkinLayout layout,
    SkinRepresentation rep,
    SkinItem item,
    bool down,
    Set<String> pressed,
  ) {
    final f = layout.map(item.frame);
    final size = (item.assetSize ?? item.frame.size) * layout.scale;
    final normal = _file(item.assetImage!);
    if (normal == null) return const SizedBox.shrink();
    final image = down
        ? _file(SkinRepresentation.pressedName(item.assetImage!)) ?? normal
        : normal;
    var transform = Matrix4.identity();
    if (down && item.kind == SkinItemKind.buttons) {
      transform = Matrix4.diagonal3Values(
        1 - 4 / size.width,
        1 - 4 / size.height,
        1,
      );
    } else if (down && item.kind == SkinItemKind.dpad) {
      const depth = 3.0, distance = 500.0;
      double theta(double r) =>
          math.sqrt(math.pow(r / distance, 2) + 2 * depth / r) - r / distance;
      final tv = theta(size.height / 2), th = theta(size.width / 2);
      final up = pressed.contains(item.inputs[0]);
      final dn = pressed.contains(item.inputs[1]);
      final lt = pressed.contains(item.inputs[2]);
      final rt = pressed.contains(item.inputs[3]);
      final diagonal = (up || dn) && (lt || rt);
      final a = diagonal ? math.max(tv, th) * 0.707 : 0.0;
      transform = Matrix4.identity()..setEntry(3, 2, -1 / distance);
      if (up) transform.rotateX(diagonal ? a : tv);
      if (dn) transform.rotateX(-(diagonal ? a : tv));
      if (lt) transform.rotateY(-(diagonal ? a : th));
      if (rt) transform.rotateY(diagonal ? a : th);
    }
    return Positioned(
      left: f.center.dx - size.width / 2,
      top: f.center.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: IgnorePointer(
        child: Opacity(
          opacity: rep.translucent ? widget.opacity : 1,
          child: Transform(
            alignment: Alignment.center,
            transform: transform,
            child: Image.file(image, fit: BoxFit.fill, gaplessPlayback: true),
          ),
        ),
      ),
    );
  }

  Widget _thumb(SkinLayout layout, SkinItem item) {
    final f = layout.map(item.frame);
    final size = (item.thumbstickSize ?? const Size(80, 80)) * layout.scale;
    final center =
        f.center + Offset(_stick.dx * f.width / 2, _stick.dy * f.height / 2);
    return Positioned(
      left: center.dx - size.width / 2,
      top: center.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: IgnorePointer(
        child: Image.file(
          File(SkinStore.imagePath(widget.skin, item.thumbstickImage!)),
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.frame, this.source, this.filter = 'Off'});
  final ui.Image? frame;
  final Rect? source;
  final String filter;

  @override
  Widget build(BuildContext context) {
    final f = frame;
    final picture = CustomPaint(
      painter: _PicturePainter(f, source),
      child: const SizedBox.expand(),
    );
    if (f == null) return picture;
    return ScreenFilter(
      filter: filter,
      rows: (source?.height ?? f.height).round(),
      columns: (source?.width ?? f.width).round(),
      child: picture,
    );
  }
}

class _PicturePainter extends CustomPainter {
  _PicturePainter(this.frame, this.source);
  final ui.Image? frame;
  final Rect? source;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    final dst = Offset.zero & size;
    if (f == null) {
      canvas.drawRect(dst, Paint()..color = Colors.black);
      return;
    }
    final src =
        source ?? Rect.fromLTWH(0, 0, f.width.toDouble(), f.height.toDouble());
    canvas.drawImageRect(
      f,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.frame != frame || old.source != source;
}

class _RectsClipper extends CustomClipper<Path> {
  _RectsClipper(this.rects);
  final List<Rect> rects;

  @override
  Path getClip(Size size) {
    final p = Path();
    for (final r in rects) {
      p.addRect(r);
    }
    return p;
  }

  @override
  bool shouldReclip(_RectsClipper old) => true;
}
