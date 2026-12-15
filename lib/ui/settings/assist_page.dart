part of 'settings_screen.dart';

/// Help for players who find games hard to see, hold or keep up with.
class AssistPage extends StatelessWidget {
  const AssistPage({super.key});

  static String summary(OrbitSettings s) {
    final on = [
      s.gameSpeed != 1,
      s.turbo.isNotEmpty,
      s.tapHoldPad || s.tapHoldButtons,
      s.oneHand != OneHand.off,
      s.colorHelp != ColorHelp.off,
    ].where((x) => x).length;
    return on == 0 ? 'Off' : '$on on';
  }

  static const _turbo = [
    PadButton.a,
    PadButton.b,
    PadButton.c,
    PadButton.x,
    PadButton.y,
    PadButton.z,
    PadButton.l,
    PadButton.r,
  ];

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Play Assist',
      children: [
        KitSection(
          header: const Text('GAME SPEED'),
          footer: const Text(
            'Slows every game down, sound included, for more time to react. '
            'Also in the game menu. Timed challenges always run at full speed.',
          ),
          children: [
            for (final (speed, name) in const [
              (1.0, 'Normal'),
              (0.75, '0.75×'),
              (0.5, '0.5×'),
            ])
              _check(
                name,
                s.gameSpeed == speed,
                () => _set(context, (s) => s.gameSpeed = speed),
              ),
          ],
        ),
        KitSection(
          header: const Text('ONE HAND'),
          footer: const Text(
            'Moves every button to one side of the screen, for playing with '
            'one thumb. In portrait, with the skins made by Retrova.',
          ),
          children: [
            for (final side in OneHand.values)
              _check(
                side.label,
                s.oneHand == side,
                () => _set(context, (s) => s.oneHand = side),
              ),
          ],
        ),
        KitSection(
          header: const Text('TAP TO HOLD'),
          footer: const Text(
            'One tap keeps a button pressed, the next one lets it go. With '
            'the D-pad, another direction takes over.',
          ),
          children: [
            _toggle(
              'D-Pad',
              s.tapHoldPad,
              (v) => _set(context, (s) => s.tapHoldPad = v),
            ),
            _toggle(
              'Other Buttons',
              s.tapHoldButtons,
              (v) => _set(context, (s) => s.tapHoldButtons = v),
            ),
          ],
        ),
        KitSection(
          header: const Text('TURBO'),
          footer: const Text(
            'These buttons press themselves ten times a second while held. '
            'Not in timed challenges.',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final b in _turbo)
                    _TurboKey(
                      b.label,
                      on: s.turbo.contains(b.name),
                      onTap: () => _set(
                        context,
                        (s) => s.turbo.remove(b.name) || s.turbo.add(b.name),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        KitSection(
          header: const Text('COLORS'),
          footer: const Text(
            'Shifts the colors of every game so that the ones you mix up '
            'become easier to tell apart.',
          ),
          children: [
            for (final help in ColorHelp.values)
              _check(
                help.label,
                s.colorHelp == help,
                () => _set(context, (s) => s.colorHelp = help),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: _ColorSample(),
            ),
          ],
        ),
      ],
    );
  }
}

class _TurboKey extends StatelessWidget {
  const _TurboKey(this.label, {required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: on,
    label: 'Turbo $label',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? OrbitColors.glow : const Color(0x1FFFFFFF),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: on ? CupertinoColors.white : OrbitColors.textDim,
          ),
        ),
      ),
    ),
  );
}

/// Signal's lamps through the chosen colors.
class _ColorSample extends StatelessWidget {
  const _ColorSample();

  @override
  Widget build(BuildContext context) {
    final matrix =
        ScreenFilters.helpMatrices[StoreScope.of(context).settings.colorHelp];
    const art = ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      child: CustomPaint(
        painter: FeaturedCoverPainter('signal'),
        size: Size(84, 84),
      ),
    );
    const echo = ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      child: CustomPaint(
        painter: FeaturedCoverPainter('echo'),
        size: Size(84, 84),
      ),
    );
    const row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [art, SizedBox(width: 16), echo],
    );
    return matrix == null
        ? row
        : ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: row);
  }
}
