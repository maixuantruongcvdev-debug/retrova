import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../widgets/orbit_kit.dart';
import '../../ui/widgets/orbit_sheet.dart';

const whatsNewVersion = '2.0';

const _items = [
  (
    'tv',
    CupertinoIcons.tv,
    'Era-True Skins',
    'Pocket LCDs, CRT TVs and 24 consoles’ worth of plastic.',
  ),
  (
    'flag.checkered',
    CupertinoIcons.flag,
    'Play Now',
    'Minute-long challenges with a score to beat.',
  ),
  (
    'link',
    CupertinoIcons.link,
    'Challenge Links',
    'Send a code; a friend plays the same moment.',
  ),
  (
    'record.circle',
    CupertinoIcons.recordingtape,
    'Last 15 Seconds',
    'Save the clip of what just happened.',
  ),
  (
    'cable.connector',
    CupertinoIcons.arrow_right_arrow_left,
    'Link Cable',
    'Two players, two phones, one game.',
  ),
  (
    'bandage',
    CupertinoIcons.wand_rays,
    'IPS & BPS Patches',
    'Translations and hacks, applied on import.',
  ),
];

Future<void> showWhatsNewIfNeeded(
  BuildContext context,
  OrbitStore store,
) async {
  final s = store.settings;
  if (s.seenWhatsNew == whatsNewVersion) return;
  final fresh = store.games.isEmpty;
  s.seenWhatsNew = whatsNewVersion;
  await store.save();
  if (fresh || !context.mounted) return;
  await showOrbitSheet<void>(
    context: context,
    scrollableBuilder: (_, _) => const WhatsNew(),
  );
}

class WhatsNew extends StatelessWidget {
  const WhatsNew({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: WithAction(
        action: OrbitAction(
          label: 'Start Playing',
          icon: CupertinoIcons.play_fill,
          onTap: () => Navigator.of(context).pop(),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 28, 0, 120),
          children: [
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0x889B6BFF), Color(0x009B6BFF)],
                  ),
                ),
                alignment: Alignment.center,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Image.asset(
                    'assets/icons/Retrova.png',
                    width: 68,
                    height: 68,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Retrova 2',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: CupertinoColors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Old-school in the hand. New-school everywhere else.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: Kit.dim),
            ),
            const SizedBox(height: 32),
            for (final (symbol, fallback, title, text) in _items)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 36,
                      height: 28,
                      child: FittedBox(
                        child: OIcon(
                          symbol,
                          fallback: fallback,
                          size: 26,
                          color: OrbitColors.glow,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: CupertinoColors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            text,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.3,
                              color: OrbitColors.textDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
