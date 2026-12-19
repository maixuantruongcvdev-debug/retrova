import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../game/controller_pad.dart';
import '../widgets/orbit_sheet.dart';

Future<void> openGuide(BuildContext context) => showOrbitSheet<void>(
  context: context,
  useNestedNavigation: true,
  scrollableBuilder: (_, controller) => GuideScreen(controller: controller),
);

class _Spot {
  const _Spot(this.x, this.y, this.label, this.text);
  final double x;
  final double y;
  final String label;
  final String text;
}

class _Shot {
  const _Shot(this.asset, this.spots, {this.caption});
  final String asset;
  final List<_Spot> spots;
  final String? caption;
}

class _Topic {
  const _Topic({
    required this.title,
    required this.blurb,
    required this.cover,
    required this.intro,
    this.shots = const [],
    this.tips = const [],
    this.demo = false,
    this.keys = false,
    this.coverAlign = Alignment.topCenter,
  });

  final Alignment coverAlign;
  final String title;
  final String blurb;
  final String cover;
  final String intro;
  final List<_Shot> shots;
  final List<String> tips;

  final bool demo;

  final bool keys;
}

String _g(String name) => 'assets/guide/$name.jpg';

final _topics = <_Topic>[
  _Topic(
    title: 'Add Your Games',
    blurb: 'Bring in the games you own',
    cover: _g('library'),
    intro:
        'Retrova plays game files you own: .nes, .sfc, .gb, .gbc, .gba, .nds, '
        '.md, .n64 and .zip. Keep them in the Files app, iCloud Drive or '
        'send them with AirDrop, then add them here.',
    shots: [
      _Shot(_g('library'), [
        _Spot(.636, .105, 'Add', 'Pick game files from Files or iCloud Drive.'),
        _Spot(
          .875,
          .197,
          'Up Next',
          'The game you played last. Tap ▶ to carry on where you stopped.',
        ),
        _Spot(.18, .475, 'Your games', 'Tap a cover to play.'),
        _Spot(.83, .93, 'Search', 'Find a game by name or console.'),
      ]),
    ],
    tips: [
      'A new game gets a cover from its own title screen.',
      'Touch and hold a cover for its options: settings, artwork, rename, '
          'delete.',
      'Opening a game file from another app also adds it.',
    ],
  ),
  _Topic(
    title: 'Find a Game',
    blurb: 'Search by name or console',
    cover: _g('search'),
    intro:
        'Tap the search button at the bottom. Type part of a name, or a '
        'console like "GBA", and the list filters as you type.',
    shots: [
      _Shot(_g('search'), [
        _Spot(.31, .63, 'Search field', 'Type a name or a console.'),
        _Spot(.17, .2, 'Results', 'Tap one to play it.'),
        _Spot(.09, .63, 'Close', 'Back to your library.'),
      ]),
    ],
  ),
  _Topic(
    title: 'Play',
    blurb: 'The screen, the buttons and the menu',
    cover: _g('play'),
    intro:
        'Your phone becomes the console: the game is on top, its controller '
        'below. Press several buttons at once, slide your thumb across the '
        'D-pad. Turn the phone sideways for a bigger picture.',
    shots: [
      _Shot(_g('play'), [
        _Spot(.5, .27, 'Game', 'The game, as the console showed it.'),
        _Spot(.5, .575, 'Menu', 'Pause, save, cheats and more.'),
        _Spot(.26, .73, 'D-pad', 'Move. Slide between directions.'),
        _Spot(.7, .73, 'Buttons', 'Jump, run, act: as on the real pad.'),
        _Spot(
          .17,
          .57,
          'L / R',
          'Shoulder buttons, on consoles that had them.',
        ),
        _Spot(.5, .93, 'Select / Start', 'Start a game, open its menu.'),
      ]),
    ],
    demo: true,
    tips: [
      'Buttons click under your finger. Turn the clicks off in Settings › '
          'Touch & Haptics.',
      'A game controller or keyboard works too: connect it and play.',
    ],
  ),
  _Topic(
    title: 'The Pause Menu',
    blurb: 'Save, screenshot, speed up',
    cover: _g('pause'),
    coverAlign: const Alignment(0, 0.55),
    intro:
        'Tap Menu while playing. The game stops and everything you need is '
        'one tap away. Tap anywhere outside the panels to go back.',
    shots: [
      _Shot(_g('pause'), [
        _Spot(.27, .736, 'Resume', 'Back to the game.'),
        _Spot(.14, .736, 'Last save', 'Jump back to your latest save.'),
        _Spot(.41, .736, 'Fast forward', 'Speed through slow parts.'),
        _Spot(.63, .63, 'Save', 'Save the game exactly here.'),
        _Spot(.82, .63, 'Photo', 'Screenshot to your Photos.'),
        _Spot(.63, .718, 'Cheats', 'Turn on cheat codes.'),
        _Spot(.82, .718, 'Hold', 'Keep buttons pressed for you.'),
        _Spot(.27, .83, 'All States', 'Every save of this game.'),
        _Spot(.73, .83, 'Speed', 'How fast Fast Forward goes.'),
        _Spot(.27, .91, 'Slow Motion', 'More time to react.'),
        _Spot(.81, .55, 'Library', 'Leave the game. It saves first.'),
      ]),
    ],
    tips: ['Your latest saves show up below the keys. Tap one to load it.'],
  ),
  _Topic(
    title: 'Save & Load',
    blurb: 'Never lose your progress',
    cover: _g('states'),
    intro:
        'A save state is a snapshot of the game at one moment: load it and you '
        'are right back there. Retrova also saves on its own when you leave a '
        'game or switch apps.',
    shots: [
      _Shot(_g('states'), [
        _Spot(.5, .32, 'Latest', 'Your newest save, with its picture.'),
        _Spot(.84, .5, 'Load', 'Go back to that moment.'),
        _Spot(.5, .15, 'Filter', 'Quick saves, your own, or all.'),
        _Spot(.38, .65, 'History', 'Every save, newest first.'),
      ]),
    ],
    tips: ['Swipe a save to the left to rename or delete it.'],
  ),
  _Topic(
    title: 'Cheats',
    blurb: 'Infinite lives and more',
    cover: _g('cheats'),
    intro:
        'Add Game Genie, Action Replay or GameShark codes, then switch them on '
        'and off while you play.',
    shots: [
      _Shot(_g('cheats'), [
        _Spot(.87, .24, 'Switch', 'Turn a cheat on or off.'),
        _Spot(.35, .24, 'Cheat', 'Touch and hold to edit it.'),
        _Spot(.5, .92, 'Add Code', 'Type a new code.'),
      ]),
    ],
  ),
  _Topic(
    title: 'Skin Studio',
    blurb: 'Design your own console',
    cover: _g('studio'),
    intro:
        'Open the Skins tab and tap Create, or tap Customize on a skin you '
        'like. The console in the studio works: press its buttons and play '
        'while you design.',
    shots: [
      _Shot(_g('studio_looks'), [
        _Spot(.53, .75, 'Look', 'A finished design to start from.'),
        _Spot(.17, .75, 'Surprise Me', 'A new design with every tap.'),
        _Spot(.5, .92, 'Tools', 'Everything you can change.'),
        _Spot(.26, .1, 'Undo and redo', 'Try anything: you can go back.'),
        _Spot(.87, .1, 'Save', 'Keep it and play with it.'),
      ], caption: 'Looks'),
      _Shot(_g('studio'), [
        _Spot(.71, .465, 'Any part', 'Tap it to change its color.'),
        _Spot(.39, .65, 'Parts', 'Body, pattern, buttons, letters, lights.'),
        _Spot(.6, .773, 'Color', 'Hue, strength and brightness.'),
        _Spot(.55, .1, 'Name', 'Tap it to name your skin.'),
      ], caption: 'Colors'),
      _Shot(_g('studio_stickers'), [
        _Spot(.61, .545, 'Corner', 'Drag it to resize and turn.'),
        _Spot(.45, .47, 'Delete', 'Takes the sticker off.'),
        _Spot(.42, .66, 'Change', 'Copy, mirror, flip, front or back.'),
        _Spot(.11, .66, 'More', 'Add another sticker, or your own text.'),
      ], caption: 'Stickers: drag them, or use two fingers'),
      _Shot(_g('studio_draw'), [
        _Spot(.5, .6, 'Console', 'Paint on it, square by square.'),
        _Spot(.26, .65, 'Tools', 'Brush, fill and eraser.'),
        _Spot(.74, .65, 'Mirror', 'Paints both sides at once.'),
        _Spot(.6, .773, 'Color', 'Any color you like.'),
      ], caption: 'Draw: two fingers zoom in'),
    ],
    tips: [
      'Buttons changes the shape of the buttons and the D-pad, and switches '
          'lights on around them.',
      'To send a skin, open it and tap ••• › Share Link. The whole skin is '
          'in the link, with its stickers and drawings.',
    ],
  ),
  _Topic(
    title: 'Skins',
    blurb: 'Choose how your games look',
    cover: _g('skins_tab'),
    intro:
        'Open the Skins tab. Tap a skin and it is on: your next game plays '
        'with it. Touch and hold a skin for a big preview.',
    shots: [
      _Shot(_g('skins_tab'), [
        _Spot(.42, .165, 'System', 'Skins for one kind of game.'),
        _Spot(.78, .265, 'In Use', 'The skin your games use now.'),
        _Spot(.2, .51, 'Skin Studio', 'Design your own.'),
        _Spot(.26, .71, 'Skins', 'Tap one to use it.'),
        _Spot(.905, .105, 'Add', 'Import a skin from Files or a link.'),
      ]),
      _Shot(_g('skins'), [
        _Spot(.5, .4, 'Preview', 'Try it: the buttons work.'),
        _Spot(.72, .913, 'Use Skin', 'Put it on.'),
        _Spot(.27, .913, 'Customize', 'Make your own version of it.'),
        _Spot(.91, .097, 'Share', 'Send the skin to a friend.'),
      ]),
    ],
    tips: [
      'One game can have its own look: touch and hold its cover › '
          'Settings › Controller Look.',
    ],
  ),
  _Topic(
    title: 'Game Options',
    blurb: 'Artwork, look and speed per game',
    cover: _g('game_settings'),
    intro:
        'Touch and hold a game in your library, then choose Settings. What you '
        'set here is for that game only.',
    shots: [
      _Shot(_g('game_settings'), [
        _Spot(.19, .28, 'About', 'Core, date added, speed.'),
        _Spot(.21, .43, 'Controller Look', 'A skin just for this game.'),
        _Spot(.44, .63, 'Play', 'Controller and fast forward for this game.'),
      ]),
      _Shot(_g('artwork'), [
        _Spot(.49, .75, 'Artwork', 'Use a photo, the clipboard or a cover.'),
      ], caption: 'Change Artwork, from the same menu'),
    ],
  ),
  _Topic(
    title: 'Two Screens',
    blurb: 'Nintendo DS games',
    cover: _g('ds'),
    intro:
        'DS games show both screens. Tap the lower one with your finger, the '
        'way you used the stylus.',
    shots: [
      _Shot(_g('ds'), [
        _Spot(.49, .21, 'Top screen', 'Watch the action here.'),
        _Spot(.49, .45, 'Touch screen', 'Tap and drag with your finger.'),
        _Spot(.17, .57, 'L', 'Shoulder button.'),
        _Spot(.81, .57, 'R', 'Shoulder button.'),
      ]),
    ],
    tips: [
      'Swap the screens in Settings › Display & AirPlay.',
      'On an iPhone Duo, closing the phone puts the game to sleep, like '
          'closing a DS.',
    ],
  ),
  _Topic(
    title: '60-Second Games',
    blurb: 'Three games made for Retrova',
    cover: _g('play_tab'),
    intro:
        'The Play tab has three games that come with Retrova: Signal, Comet '
        'and Echo. You have one minute to score as high as you can.',
    shots: [
      _Shot(_g('play_tab'), [
        _Spot(.8, .272, 'Play', 'Start a run.'),
        _Spot(.4, .272, 'Best', 'Your best score so far.'),
        _Spot(.2, .68, 'Have a Code?', 'Type the code of a friend.'),
      ]),
    ],
    tips: ['After a run, Last 15 Seconds saves the end of it as a clip.'],
  ),
  _Topic(
    title: 'Race a Friend',
    blurb: 'Their run next to yours',
    cover: _g('race'),
    intro:
        'After a run, tap Challenge a Friend and send the link. Your friend '
        'gets exactly the same run, and your score counts along on their '
        'screen, second by second. No account needed.',
    shots: [
      _Shot(_g('race'), [
        _Spot(.32, .064, 'Time', 'One minute.'),
        _Spot(.478, .064, 'You', 'Your score.'),
        _Spot(.66, .064, 'Your friend', 'What they had at this very moment.'),
      ]),
    ],
    tips: [
      'Without a link you race against your own best run.',
      'A code is shorter than a link. It has the same run and the final '
          'score, but not the score along the way.',
    ],
  ),
  _Topic(
    title: 'Play Assist',
    blurb: 'Make any game easier to play',
    cover: _g('assist'),
    intro:
        'Settings › Play Assist changes how every game plays: slower, with '
        'one hand, with fewer presses or with other colors.',
    shots: [
      _Shot(_g('assist'), [
        _Spot(.5, .35, 'Game Speed', 'Slow games down, sound included.'),
        _Spot(.5, .675, 'One Hand', 'All buttons on one side.'),
        _Spot(.5, .94, 'Tap to Hold', 'One tap keeps a button pressed.'),
      ]),
    ],
    tips: [
      'Further down: buttons that fire on their own, and colors that are '
          'easier to tell apart.',
      'Slow Motion is also in the pause menu.',
    ],
  ),
  _Topic(
    title: 'Journal',
    blurb: 'Your play time, day by day',
    cover: _g('journal'),
    intro:
        'Retrova keeps a diary of your games. It stays on this device, and '
        'you can turn it off or clear it at the bottom of the page.',
    shots: [
      _Shot(_g('journal'), [
        _Spot(.5, .29, 'Your week', 'Play time for each day.'),
        _Spot(.8, .45, 'Share My Week', 'A picture to send to friends.'),
        _Spot(
          .3,
          .58,
          'Every time you played',
          'Tap one to play it again or remove it.',
        ),
      ]),
    ],
  ),
  _Topic(
    title: 'Widget & Siri',
    blurb: 'One tap to your game',
    cover: _g('widget'),
    intro:
        'Touch and hold the Home Screen, tap Edit › Add Widget and look for '
        'Retrova. The widget shows your last game and your best scores. Tap it '
        'to carry on.',
    shots: [_Shot(_g('widget'), [], caption: 'Medium and small')],
    tips: [
      'Say "Continue my game in Retrova" or "Play Comet in Retrova" to Siri.',
      'Both are also in the Shortcuts app.',
      'There is a widget for the Lock Screen too.',
    ],
  ),
  _Topic(
    title: 'iPad, iPhone Duo & TV',
    blurb: 'Bigger screens, more ways to play',
    cover: _g('ipad'),
    intro:
        'Retrova lays itself out for every screen and every way you hold it.',
    shots: [
      _Shot(_g('ipad'), [
        _Spot(.18, .25, 'Settings', 'The list on the left…'),
        _Spot(
          .66,
          .15,
          'Detail',
          '…the page on the right, like iPad Settings.',
        ),
      ], caption: 'iPad: more games across, Settings side by side'),
      _Shot(_g('duo'), [
        _Spot(.5, .25, 'Screen', 'The game on the upper half.'),
        _Spot(.5, .75, 'Controller', 'The keys on the lower half.'),
      ], caption: 'iPhone Duo half open, like a laptop'),
    ],
    tips: [
      'iPad: touch and hold a game › Open in New Window to play beside '
          'another app.',
      'TV: start AirPlay from Control Center. The game fills the TV and your '
          'phone becomes the controller.',
      'Sideways on any device, the keys get their own columns beside the '
          'picture.',
    ],
  ),
  _Topic(
    title: 'Controllers & Keyboard',
    blurb: 'Play with real buttons',
    cover: _g('tv'),
    intro:
        'Pair an Xbox, PlayStation, Switch or MFi controller in the iPhone '
        'Settings app. Retrova finds it on its own and hides the on-screen '
        'buttons. Up to four players: choose who is who in Settings › '
        'Controllers.',
    tips: [
      'With a real controller the game fills the screen. Touch and hold the '
          'picture to move it, double-tap it to put it back.',
    ],
    keys: true,
  ),
];

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key, this.controller});
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: sheetPageBar(
        'How to Use Retrova',
        trailing: const SheetCloseButton(),
      ),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, c) {
            final columns = math.max(2, (c.maxWidth - 32 + 14) ~/ 220);
            return CustomScrollView(
              controller: controller,
              slivers: [
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 18),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Short guides with real pictures of the app. Pick one.',
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.35,
                        color: OrbitColors.textDim,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 60),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: _topics.length,
                    itemBuilder: (context, i) =>
                        _TopicCard(topic: _topics[i], number: i + 1),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic, required this.number});
  final _Topic topic;
  final int number;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${topic.title}. ${topic.blurb}',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () => Navigator.of(context).push(
        CupertinoPageRoute<void>(builder: (_) => _TopicPage(topic: topic)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x24FFFFFF), width: 0.6),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    topic.cover,
                    fit: BoxFit.cover,
                    alignment: topic.coverAlign,
                    cacheWidth: 420,
                  ),
                  Positioned(left: 10, top: 10, child: _Badge(number)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            topic.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.white,
            ),
          ),
          Text(
            topic.blurb,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: OrbitColors.textDim),
          ),
        ],
      ),
    ),
  );
}

class _TopicPage extends StatelessWidget {
  const _TopicPage({required this.topic});
  final _Topic topic;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: sheetPageBar(topic.title),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 80),
          children: [
            Text(
              topic.intro,
              style: const TextStyle(
                fontSize: 17,
                height: 1.4,
                color: CupertinoColors.white,
              ),
            ),
            for (final shot in topic.shots) ...[
              const SizedBox(height: 22),
              if (shot.caption != null) ...[
                Text(
                  shot.caption!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB896FF),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 300, child: _MarkedShot(shot)),
                    const SizedBox(width: 24),
                    Expanded(child: _Legend(shot.spots)),
                  ],
                )
              else ...[
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: _MarkedShot(shot),
                  ),
                ),
                const SizedBox(height: 16),
                _Legend(shot.spots),
              ],
            ],
            if (topic.demo) ...[
              const SizedBox(height: 26),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: const _PadDemo(),
                ),
              ),
            ],
            if (topic.keys) ...[const SizedBox(height: 22), const _Keys()],
            if (topic.tips.isNotEmpty) ...[
              const SizedBox(height: 22),
              for (final t in topic.tips) _Tip(t),
            ],
          ],
        ),
      ),
    );
  }
}

class _MarkedShot extends StatefulWidget {
  const _MarkedShot(this.shot);
  final _Shot shot;

  @override
  State<_MarkedShot> createState() => _MarkedShotState();
}

class _MarkedShotState extends State<_MarkedShot>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shot = widget.shot;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0x33FFFFFF), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Image.asset(shot.asset, width: c.maxWidth, cacheWidth: 900),
            for (final (i, s) in shot.spots.indexed)
              Positioned(
                left: s.x * c.maxWidth - 26,
                top: s.y * c.maxWidth * _heightFor(shot.asset) - 26,
                child: _Marker(i + 1, _pulse, delay: i * 0.08),
              ),
          ],
        ),
      ),
    );
  }

  static double _heightFor(String asset) => switch (asset) {
    'assets/guide/duo.jpg' => 1309 / 900,
    'assets/guide/ipad.jpg' => 1200 / 900,
    _ => 1955 / 900,
  };
}

class _Marker extends StatelessWidget {
  const _Marker(this.n, this.pulse, {this.delay = 0});
  final int n;
  final Animation<double> pulse;
  final double delay;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: 28,
    child: AnimatedBuilder(
      animation: pulse,
      builder: (_, child) {
        final t = (pulse.value + 1 - delay) % 1.0;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: 1 + t * 0.9,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: OrbitColors.glow.withValues(alpha: (1 - t) * 0.9),
                    width: 2,
                  ),
                ),
              ),
            ),
            child!,
          ],
        );
      },
      child: _Badge(n),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.n);
  final int n;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: OrbitColors.glow,
      boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 6)],
    ),
    child: Text(
      '$n',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: CupertinoColors.white,
      ),
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend(this.spots);
  final List<_Spot> spots;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, s) in spots.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Badge(i + 1),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${s.label}  ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: s.text,
                        style: const TextStyle(color: OrbitColors.textDim),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.35,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Tip extends StatelessWidget {
  const _Tip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0x1A9B6BFF),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0x339B6BFF), width: 0.6),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          CupertinoIcons.lightbulb_fill,
          size: 18,
          color: Color(0xFFB896FF),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.35,
              color: CupertinoColors.white,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PadDemo extends StatefulWidget {
  const _PadDemo();

  @override
  State<_PadDemo> createState() => _PadDemoState();
}

class _PadDemoState extends State<_PadDemo> {
  Set<PadButton> _down = const {};

  static String _name(PadButton b) => switch (b) {
    PadButton.up => 'Up',
    PadButton.down => 'Down',
    PadButton.left => 'Left',
    PadButton.right => 'Right',
    _ =>
      b.name
          .toUpperCase()
          .replaceAll('SELECT', 'Select')
          .replaceAll('START', 'Start'),
  };

  @override
  Widget build(BuildContext context) {
    final names = [for (final b in _down) _name(b)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Try it',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: CupertinoColors.white,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Press the buttons, several at once, or slide across the D-pad.',
          style: TextStyle(fontSize: 15, color: OrbitColors.textDim),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 120),
          child: Text(
            names.isEmpty ? 'Nothing pressed' : names.join(' + '),
            key: ValueKey(names.join()),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: names.isEmpty ? const Color(0x59FFFFFF) : OrbitColors.glow,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 300,
            child: ColoredBox(
              color: const Color(0xFF111114),
              child: ControllerPad(
                system: GameSystem.snes,
                landscape: false,
                opacity: 1,
                haptics: true,
                theme: RetroSkin.classicFor(GameSystem.snes).id,
                onChanged: (s) => setState(() => _down = {...s}),
                onMenuDown: () {},
                onMenuUp: () {},
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Keys extends StatelessWidget {
  const _Keys();

  static const _rows = [
    ('Arrow keys', 'D-pad'),
    ('Z  X', 'B  A'),
    ('A  S', 'Y  X'),
    ('Q  W', 'L  R'),
    ('Return', 'Start'),
    ('Space', 'Select'),
    ('Esc', 'Pause menu'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Keyboard',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: CupertinoColors.white,
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        'An iPad keyboard or any Bluetooth keyboard plays too:',
        style: TextStyle(fontSize: 15, color: OrbitColors.textDim),
      ),
      const SizedBox(height: 12),
      for (final (key, does) in _rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 110),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1C20),
                  borderRadius: BorderRadius.circular(9),
                  border: const Border(
                    bottom: BorderSide(color: Color(0xFF3A3A40), width: 3),
                  ),
                ),
                child: Text(
                  key,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                does,
                style: const TextStyle(
                  fontSize: 16,
                  color: OrbitColors.textDim,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
