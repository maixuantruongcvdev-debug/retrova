import 'dart:ui' as ui;

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import 'motion.dart';

bool nativeGlassOk(BuildContext context) {
  if (!PlatformInfo.isIOS26OrHigher()) return false;
  final route = ModalRoute.of(context);
  if (route == null || route.isCurrent) return true;
  return route.animation?.status == AnimationStatus.reverse;
}

/// A button with a name in the glass of iOS 26, drawn by the system where it
/// can be. As wide as its name unless [expand] is set.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.selected,
    this.expand = false,
    this.height = 40,
  });
  final String label;

  /// Null turns the button off.
  final VoidCallback? onTap;

  /// In the colour of the app, for what people most likely want to do.
  final bool filled;

  /// For one of several choices, whether it is the chosen one.
  final bool? selected;
  final bool expand;
  final double height;

  bool get _large => height >= 48;

  static double _widthOf(String label, double size) {
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = text.width;
    text.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final bright = filled || (selected ?? false);
    final size = _large ? 17.0 : 15.0;
    // The system keeps 16 points free on both sides of the name.
    final width = expand ? double.infinity : _widthOf(label, size) + 38;
    if (nativeGlassOk(context)) {
      return Semantics(
        button: true,
        selected: selected,
        child: SizedBox(
          width: width,
          height: height,
          child: AdaptiveButton(
            key: ValueKey(label),
            onPressed: onTap,
            enabled: onTap != null,
            label: label,
            color: OrbitColors.glow,
            textColor: CupertinoColors.white,
            style: bright
                ? AdaptiveButtonStyle.prominentGlass
                : AdaptiveButtonStyle.glass,
            size: _large ? AdaptiveButtonSize.large : AdaptiveButtonSize.medium,
            useSmoothRectangleBorder: false,
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            width: width,
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bright ? OrbitColors.glow : const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(height / 2),
              border: Border.all(color: const Color(0x29FFFFFF), width: 0.5),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
