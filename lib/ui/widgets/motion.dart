import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);
  static const curve = Curves.easeOutCubic;
  static const curveIn = Curves.easeInCubic;
}

class HudSlot extends StatelessWidget {
  const HudSlot({
    super.key,
    required this.child,
    this.from = const Offset(0, -0.25),
    this.duration = Motion.normal,
  });
  final Widget? child;
  final Offset from;
  final Duration duration;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: child == null,
    child: AnimatedSwitcher(
      duration: duration,
      reverseDuration: Motion.fast,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curveIn,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: from, end: Offset.zero).animate(anim),
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(anim),
            child: child,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(key: ValueKey('hud-empty')),
    ),
  );
}

class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: Motion.normal,
    curve: Motion.curve,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: Motion.normal,
      reverseDuration: Motion.fast,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curveIn,
      child: visible
          ? KeyedSubtree(key: const ValueKey('on'), child: child)
          : const SizedBox(key: ValueKey('off'), width: double.infinity),
    ),
  );
}

class FadeIndexedStack extends StatefulWidget {
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });
  final int index;
  final List<Widget> children;

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.fast)
    ..value = 1;
  late int _shown = widget.index;

  @override
  void didUpdateWidget(FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (widget.index != _shown) {
      _shown = widget.index;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: CurvedAnimation(parent: _c, curve: Motion.curve),
    child: ScaleTransition(
      scale: Tween(
        begin: 0.985,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _c, curve: Motion.curve)),
      child: IndexedStack(index: _shown, children: widget.children),
    ),
  );
}

class ZoomRoute<T> extends PageRoute<T> {
  ZoomRoute({required this.builder, this.from, super.settings});

  final WidgetBuilder builder;

  final Rect? from;

  @override
  Duration get transitionDuration => Motion.slow;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  bool get opaque => true;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final size = MediaQuery.sizeOf(context);
    final full = Offset.zero & size;
    final start =
        from ??
        Rect.fromCenter(
          center: full.center,
          width: size.width * 0.6,
          height: size.height * 0.6,
        );
    final t = CurvedAnimation(
      parent: animation,
      curve: Curves.fastEaseInToSlowEaseOut,
      reverseCurve: Curves.easeInOutCubic,
    );
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (context, child) {
        if (animation.status == AnimationStatus.completed) return child!;
        final v = t.value;
        final rect = Rect.lerp(start, full, v)!;
        final scale = rect.width / size.width;
        final radius = 12 + (_screenRadius - 12) * v;
        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: CupertinoColors.black.withValues(
                  alpha: (v * 1.6).clamp(0.0, 1.0),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: Opacity(
                opacity: (v * 3).clamp(0.0, 1.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: OverflowBox(
                    minWidth: size.width,
                    maxWidth: size.width,
                    minHeight: size.height,
                    maxHeight: size.height,
                    child: Transform.scale(
                      scale: scale,
                      child: SizedBox.fromSize(size: size, child: child),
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

  static const _screenRadius = 44.0;
}

Rect? rectOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

Rect? zoomSource(BuildContext context) {
  final r = rectOf(context);
  if (r == null) return null;
  if (r.height > MediaQuery.sizeOf(context).height * 0.5) return null;
  if (r.height > r.width) return Rect.fromLTWH(r.left, r.top, r.width, r.width);
  return r;
}

class SpringCurve extends Curve {
  const SpringCurve({this.damping = 0.78, this.omega = 11});
  final double damping;
  final double omega;

  @override
  double transformInternal(double t) {
    final wd = omega * math.sqrt(1 - damping * damping);
    final e = math.exp(-damping * omega * t);
    return 1 - e * (math.cos(wd * t) + damping * omega / wd * math.sin(wd * t));
  }
}

class RiseScope extends InheritedWidget {
  const RiseScope({
    super.key,
    required this.order,
    required this.count,
    required super.child,
  });

  final double order;
  final double count;

  double get start => count <= 1 ? 0.0 : 0.3 * order / (count - 1);

  double get delaySeconds => start * Rise.entrance.inMilliseconds / 1000;

  static RiseScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RiseScope>();

  static RiseScope? entering(BuildContext context) {
    final s = maybeOf(context);
    if (s == null || s.count <= 0) return null;
    final a = ModalRoute.of(context)?.animation;
    return a?.status == AnimationStatus.forward ? s : null;
  }

  @override
  bool updateShouldNotify(RiseScope old) =>
      old.order != order || old.count != count;
}

class Rise extends StatelessWidget {
  const Rise({
    super.key,
    required this.order,
    required this.count,
    required this.child,
    this.distance = Rise.travel,
  });

  static const entrance = Duration(milliseconds: 700);

  static const travel = 90.0;

  final double order;
  final double count;
  final double distance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final anim = ModalRoute.of(context)?.animation;
    if (anim == null) return child;
    final start = RiseScope(order: order, count: count, child: child).start;
    final move = CurvedAnimation(
      parent: anim,
      curve: Interval(
        start,
        math.min(1, start + 0.7),
        curve: const SpringCurve(),
      ),
      reverseCurve: Curves.easeOutCubic,
    );
    final fade = CurvedAnimation(
      parent: anim,
      curve: Interval(start, math.min(1, start + 0.3), curve: Curves.easeOut),
      reverseCurve: const Interval(0.3, 1, curve: Curves.easeOut),
    );
    return AnimatedBuilder(
      animation: anim,
      child: RepaintBoundary(child: child),
      builder: (_, child) {
        final v = move.value;
        return Opacity(
          opacity: fade.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * distance),
            child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
          ),
        );
      },
    );
  }
}

class ScopedRise extends StatelessWidget {
  const ScopedRise({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = RiseScope.maybeOf(context);
    return s == null || s.count <= 0
        ? child
        : Rise(order: s.order, count: s.count, child: child);
  }
}
