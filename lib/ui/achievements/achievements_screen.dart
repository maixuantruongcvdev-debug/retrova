import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../core/achievements.dart';
import '../widgets/orbit_kit.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final ra = RetroAchievements.instance;
    final all = ra.achievements()
      ..sort((a, b) => (b.unlocked ? 1 : 0) - (a.unlocked ? 1 : 0));
    final earned = all.where((a) => a.unlocked).toList();
    final points = earned.fold<int>(0, (n, a) => n + a.points);
    final total = all.fold<int>(0, (n, a) => n + a.points);
    final shown = switch (_filter) {
      'Earned' => earned,
      'Locked' => all.where((a) => !a.unlocked).toList(),
      _ => all,
    };
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 60),
          children: [
            KitHeader(
              ra.gameTitle ?? 'Achievements',
              subtitle: 'RetroAchievements',
              leading: const SheetBackButton(),
            ),
            if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: KitEmpty(
                  symbol: 'trophy',
                  fallback: CupertinoIcons.rosette,
                  title: 'No Achievements',
                  message: 'This game has no achievements yet.',
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: OrbitCard(
                  radius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${ra.unlockedCount}',
                            style: const TextStyle(
                              fontSize: 40,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: OrbitColors.glow,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 6, bottom: 4),
                            child: Text(
                              'of ${ra.totalCount} earned',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: CupertinoColors.white,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '$points / $total pts',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Kit.dim,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      KitMeter(
                        ra.totalCount == 0
                            ? 0
                            : ra.unlockedCount / ra.totalCount,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              KitSegments(
                labels: const ['All', 'Earned', 'Locked'],
                selected: const ['All', 'Earned', 'Locked'].indexOf(_filter),
                onChanged: (i) => setState(
                  () => _filter = const ['All', 'Earned', 'Locked'][i],
                ),
              ),
              const SizedBox(height: 12),
              for (final a in shown) AchievementRow(a),
            ],
          ],
        ),
      ),
    );
  }
}

class AchievementRow extends StatelessWidget {
  const AchievementRow(this.a, {super.key});
  final Achievement a;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: OrbitCard(
        highlight: a.unlocked,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            AchievementBadge(a.badgeUrl, size: 56, dim: !a.unlocked),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: CupertinoColors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    a.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: OrbitColors.textDim,
                    ),
                  ),
                  if (a.progress.isNotEmpty && !a.unlocked) ...[
                    const SizedBox(height: 4),
                    Text(
                      a.progress,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: OrbitColors.glow,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: a.unlocked ? OrbitColors.glow : const Color(0x1AFFFFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${a.points}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: CupertinoColors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AchievementBadge extends StatelessWidget {
  const AchievementBadge(
    this.url, {
    super.key,
    this.size = 44,
    this.dim = false,
  });
  final String url;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      CupertinoIcons.rosette,
      size: size * 0.7,
      color: OrbitColors.textDim,
    );
    final ok = url.startsWith('https://');
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: SizedBox.square(
        dimension: size,
        child: ok
            ? Opacity(
                opacity: dim ? 0.45 : 1,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                ),
              )
            : placeholder,
      ),
    );
  }
}
