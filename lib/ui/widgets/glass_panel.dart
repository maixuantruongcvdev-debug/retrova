import 'dart:ui' as ui;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'motion.dart';

bool nativeGlassOk(BuildContext context) {
  if (!PlatformInfo.isIOS26OrHigher()) return false;
  final route = ModalRoute.of(context);
  if (route == null || route.isCurrent) return true;
  return route.animation?.status == AnimationStatus.reverse;
}

class GlassPanel extends StatefulWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.radius = 28,
    this.padding = EdgeInsets.zero,
    this.riseContent = true,
  });

  final Widget child;
  final double? width;
  final double? height;
  final double radius;
  final EdgeInsets padding;

  final bool riseContent;

  @override
  State<GlassPanel> createState() => _GlassPanelState();
}

class _GlassPanelState extends State<GlassPanel> {
  MethodChannel? _channel;
  Animation<double>? _route;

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
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.reverse) {
      _channel?.invokeMethod<void>('hide', Rise.travel * 0.6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = RiseScope.maybeOf(context);
    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (scope != null && widget.riseContent) {
      content = Rise(order: scope.order, count: scope.count, child: content);
    }
    if (nativeGlassOk(context)) {
      final entering = RiseScope.entering(context);
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: UiKitView(
                  viewType: 'orbit/glass_panel',
                  creationParams: {
                    'radius': widget.radius,
                    'delay': entering?.delaySeconds ?? 0.0,
                    'distance': entering != null ? Rise.travel : 0.0,
                  },
                  creationParamsCodec: const StandardMessageCodec(),
                  hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                  onPlatformViewCreated: (id) =>
                      _channel = MethodChannel('orbit/glass_panel/$id'),
                ),
              ),
            ),
            Positioned.fill(child: content),
          ],
        ),
      );
    }
    final r = BorderRadius.circular(widget.radius);
    final panel = ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x33FFFFFF), Color(0x1AFFFFFF)],
            ),
            border: Border.all(color: const Color(0x29FFFFFF), width: 0.6),
          ),
          child: RiseScope(
            order: 0,
            count: 0,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
    return scope == null
        ? panel
        : Rise(order: scope.order, count: scope.count, child: panel);
  }
}

class MenuBackdrop extends StatefulWidget {
  const MenuBackdrop({super.key});

  static bool get native =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  State<MenuBackdrop> createState() => _MenuBackdropState();
}

class _MenuBackdropState extends State<MenuBackdrop> {
  MethodChannel? _channel;
  Animation<double>? _route;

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
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.reverse) _channel?.invokeMethod<void>('hide');
  }

  @override
  Widget build(BuildContext context) {
    if (MenuBackdrop.native) {
      return IgnorePointer(
        child: UiKitView(
          viewType: 'orbit/glass_panel',
          creationParams: const {'backdrop': true},
          creationParamsCodec: const StandardMessageCodec(),
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          onPlatformViewCreated: (id) =>
              _channel = MethodChannel('orbit/glass_panel/$id'),
        ),
      );
    }
    final anim = _route ?? const AlwaysStoppedAnimation(1.0);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: anim,
        builder: (_, _) {
          final t = Curves.easeOut.transform(anim.value.clamp(0.0, 1.0));
          return BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24 * t, sigmaY: 24 * t),
            child: ColoredBox(
              color: CupertinoColors.black.withValues(alpha: 0.32 * t),
            ),
          );
        },
      ),
    );
  }
}
