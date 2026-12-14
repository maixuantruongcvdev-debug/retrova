import 'package:flutter/cupertino.dart';

import '../../platform/app_store.dart';
import '../widgets/motion.dart';
import 'pixel_art.dart';
import 'welcome_button.dart';

/// Stands in front of the library while the App Store has a newer version.
Route<void> updateRoute(StoreRelease release) => PageRouteBuilder<void>(
  opaque: false,
  barrierDismissible: false,
  barrierColor: const Color(0xD9000000),
  barrierLabel: 'Update Retrova',
  transitionDuration: Motion.slow,
  reverseTransitionDuration: Motion.normal,
  pageBuilder: (_, _, _) => UpdateScreen(release: release),
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Motion.curve),
    child: ScaleTransition(
      scale: Tween(
        begin: 0.92,
        end: 1.0,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
      child: child,
    ),
  ),
);

class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key, required this.release});
  final StoreRelease release;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final required = widget.release.required;
    return PopScope(
      canPop: !required,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF2A1B66), Color(0xFF121116)],
                    stops: [0, 0.62],
                  ),
                  border: Border.all(color: const Color(0x2EFFFFFF)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 150,
                      child: AnimatedBuilder(
                        animation: _turn,
                        builder: (context, _) => CustomPaint(
                          painter: PixelPlanetPainter(turn: 0.45 + _turn.value),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Time to Update',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Retrova ${widget.release.version} is on the App Store. '
                      '${required ? 'Update to keep playing. ' : ''}'
                      'Your games and saves stay where they are.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        color: Color(0xB3EBEBF5),
                      ),
                    ),
                    const SizedBox(height: 22),
                    WelcomeButton(
                      label: 'Update',
                      icon: CupertinoIcons.arrow_down_circle_fill,
                      onTap: AppStore.instance.openPage,
                    ),
                    if (required)
                      const SizedBox(height: 10)
                    else
                      CupertinoButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Not Now'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
