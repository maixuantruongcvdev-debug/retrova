import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import 'pixel_art.dart';

/// Opens on the black of the launch screen, switches on like an old TV, builds
/// the planet and the name, then fades into whatever lies below it.
Route<void> splashRoute() => PageRouteBuilder<void>(
  transitionDuration: Duration.zero,
  reverseTransitionDuration: const Duration(milliseconds: 380),
  pageBuilder: (_, _, _) => const SplashScreen(),
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Curves.easeInOut),
    child: ScaleTransition(
      scale: Tween(
        begin: 1.12,
        end: 1.0,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeInOutCubic)),
      child: child,
    ),
  ),
);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  bool _left = false;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) _c.duration = const Duration(milliseconds: 700);
    _c.forward().whenComplete(_leave);
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    final route = ModalRoute.of(context)!;
    final navigator = Navigator.of(context);
    // A game opened from the Home Screen can already be on top.
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Retrova',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _leave,
      child: ColoredBox(
        color: CupertinoColors.black,
        child: LayoutBuilder(
          builder: (context, box) {
            final side = math.min(
              math.min(box.maxWidth * 0.62, box.maxHeight * 0.5),
              340.0,
            );
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _still ? 1.0 : _c.value;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: PixelStarsPainter(
                        time: t * 3,
                        strength: _part(t, 0.2, 0.5),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CustomPaint(
                            size: Size.square(side),
                            painter: PixelPlanetPainter(
                              turn: 0.1 + t * 0.35,
                              reveal: _part(t, 0.16, 0.5),
                            ),
                          ),
                          SizedBox(height: side * 0.04),
                          CustomPaint(
                            size: Size(side * 0.86, side * 0.17),
                            painter: PixelNamePainter(
                              shown: _part(t, 0.42, 0.74) * 7,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (t < 0.34) CustomPaint(painter: _PowerOn(t / 0.34)),
                  ],
                );
              },
            );
          },
        ),
      ),
    ),
  );
}

/// The bright line of a picture tube that opens into a full picture.
class _PowerOn extends CustomPainter {
  _PowerOn(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = Curves.easeOutCubic.transform((t / 0.4).clamp(0.0, 1.0));
    final tall = Curves.easeInCubic.transform(((t - 0.35) / 0.35).clamp(0, 1));
    final fade = 1 - ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * wide,
      height: math.max(3, size.height * tall * 0.9),
    );
    final glow = 0.9 * fade * (1 - tall * 0.72);
    canvas.drawRect(
      rect.inflate(10),
      Paint()
        ..color = const Color(0xFF9B6BFF).withValues(alpha: glow * 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF9B6BFF).withValues(alpha: 0),
            const Color(0xFFF1EAFF).withValues(alpha: glow),
            const Color(0xFF9B6BFF).withValues(alpha: 0),
          ],
          stops: tall == 0 ? const [0, 0.5, 1] : const [0.02, 0.5, 0.98],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_PowerOn old) => old.t != t;
}
