import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_code.dart';
import '../../skins/skin_decor.dart';
import '../../skins/skin_looks.dart';
import '../../skins/skin_paint.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass_panel.dart';
import '../widgets/motion.dart';
import 'studio_effects.dart';
import 'studio_preview.dart';

/// Opens Skin Studio on [from]. Returns the saved skin, or null.
Future<RetroSkin?> openSkinStudio(BuildContext context, RetroSkin from) =>
    Navigator.of(context, rootNavigator: true).push<RetroSkin>(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) => SkinStudio(from: from),
      ),
    );

/// Picks a console first, then opens Skin Studio on a ready-made look.
Future<RetroSkin?> startSkinStudio(
  BuildContext context, {
  GameSystem? system,
}) async {
  final bases = [
    for (final f in RetroFamily.values)
      RetroSkin.all.firstWhere((s) => s.family == f),
  ];
  final fit = bases.where((s) => s.system == system).toList();
  final base = fit.length == 1
      ? fit.first
      : await Navigator.of(context, rootNavigator: true).push<RetroSkin>(
          CupertinoPageRoute(
            fullscreenDialog: true,
            builder: (_) => _ConsolePicker(bases: fit.isEmpty ? bases : fit),
          ),
        );
  if (base == null || !context.mounted) return null;
  final look = SkinLook.all[math.Random().nextInt(SkinLook.all.length)];
  return openSkinStudio(context, look.on(base).remade(id: '', name: look.name));
}

class _ConsolePicker extends StatelessWidget {
  const _ConsolePicker({required this.bases});
  final List<RetroSkin> bases;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: GlassIconButton(
                symbol: 'xmark',
                fallback: CupertinoIcons.xmark,
                label: 'Close',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(
                'Pick a Console',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: OrbitColors.text,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: Text(
                'Your skin is for games of this kind.',
                style: TextStyle(fontSize: 16, color: OrbitColors.textDim),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => GridView.count(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                  crossAxisCount: math.max(2, c.maxWidth ~/ 240),
                  mainAxisSpacing: 18,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.1,
                  children: [
                    for (final (i, b) in bases.indexed)
                      Semantics(
                        button: true,
                        label: b.era,
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).pop(b),
                          child: Column(
                            children: [
                              Expanded(
                                child: IgnorePointer(
                                  child: RetroSkinPreview(
                                    // Shows off a look on every console.
                                    skin: SkinLook.all[i % SkinLook.all.length]
                                        .on(b),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                b.era,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: OrbitColors.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Tool {
  looks('Looks', CupertinoIcons.sparkles),
  colors('Colors', CupertinoIcons.paintbrush_fill),
  buttons('Buttons', CupertinoIcons.gamecontroller_fill),
  pattern('Pattern', CupertinoIcons.square_grid_3x2_fill),
  finish('Finish', CupertinoIcons.drop_fill),
  stickers('Stickers', CupertinoIcons.smiley_fill),
  draw('Draw', CupertinoIcons.pencil);

  const _Tool(this.label, this.icon);
  final String label;
  final IconData icon;
}

class SkinStudio extends StatefulWidget {
  const SkinStudio({super.key, required this.from});
  final RetroSkin from;

  @override
  State<SkinStudio> createState() => _SkinStudioState();
}

class _SkinStudioState extends State<SkinStudio> {
  late final _start = widget.from.made
      ? widget.from
      : widget.from.remade(name: 'My ${widget.from.name}');
  late RetroSkin _skin = _start;
  final _before = <RetroSkin>[];
  final _after = <RetroSkin>[];
  final _random = math.Random();
  final _stage = GlobalKey<StudioPreviewState>();
  _Tool _tool = _Tool.looks;
  SkinSpot? _spot;
  int _wave = 0;

  /// While a surprise is picked, or the skin is saved.
  bool _busy = false;

  int? _picked;
  Color _ink = const Color(0xFFFFD83D);
  bool _erase = false, _fill = false, _mirror = false;
  int _brush = 1;

  bool get _isNew => !widget.from.id.startsWith(RetroSkin.madePrefix);

  SkinExtras get _extras => _skin.extras;

  /// With a [wave] the new look spreads over the old one.
  void _change(RetroSkin next, {bool step = true, bool wave = false}) {
    if (_busy) return;
    if (step) _keepStep();
    setState(() {
      _skin = next;
      if (wave) _wave++;
    });
  }

  void _keepStep() {
    _after.clear();
    _before.add(_skin);
    if (_before.length > 80) _before.removeAt(0);
  }

  void _extra(SkinExtras next, {bool step = true, bool wave = false}) =>
      _change(
        _skin.remade(extras: next),
        step: step,
        wave: wave,
      );

  void _travel(List<RetroSkin> from, List<RetroSkin> to) {
    if (from.isEmpty || _busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      to.add(_skin);
      _skin = from.removeLast();
      _picked = null;
      _wave++;
    });
  }

  void _undo() => _travel(_before, _after);
  void _redo() => _travel(_after, _before);

  /// A few designs fly past before one stays.
  Future<void> _surprise() async {
    if (_busy) return;
    _keepStep();
    _busy = true;
    if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      for (var i = 0; i < 5; i++) {
        HapticFeedback.selectionClick();
        setState(() => _skin = SkinLook.surprise(_skin, _random));
        await Future<void>.delayed(Duration(milliseconds: 70 + i * 22));
        if (!mounted) return;
      }
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = false;
      _skin = SkinLook.surprise(_skin, _random);
      _wave++;
    });
  }

  List<(SkinSpot, String)> get _spots {
    final faces = [
      for (final b in _skin.system.faceButtons)
        if (b != PadButton.z) b,
    ];
    return [
      (bodySpot, 'Body'),
      if (_skin.pattern != SkinPattern.plain)
        ((part: SkinPart.pattern, button: null), 'Pattern'),
      ((part: SkinPart.dpad, button: null), 'D-Pad'),
      ((part: SkinPart.buttons, button: null), 'Buttons'),
      for (final b in [...faces]..sort((a, b) => a.index - b.index))
        ((part: SkinPart.buttons, button: b), b.label),
      if (_skin.system == GameSystem.n64)
        ((part: SkinPart.buttons, button: PadButton.cUp), 'C'),
      if (_skin.system.hasShoulders)
        ((part: SkinPart.shoulders, button: null), 'Shoulders'),
      (
        (part: SkinPart.pills, button: null),
        _skin.system == GameSystem.n64 ? 'Start' : 'Start & Select',
      ),
      if (_skin.handheld)
        ((part: SkinPart.frame, button: null), 'Screen Frame')
      else if (_skin.family == RetroFamily.nes)
        ((part: SkinPart.frame, button: null), 'Panel')
      else if (_skin.family == RetroFamily.genesis)
        ((part: SkinPart.frame, button: null), 'Button Rings'),
      ((part: SkinPart.letters, button: null), 'Letters'),
      if (_skin.tv) ((part: SkinPart.tv, button: null), 'TV'),
      if (_extras.light != null)
        ((part: SkinPart.lights, button: null), 'Lights'),
    ];
  }

  Color _colorOf(SkinSpot spot) => switch (spot.part) {
    SkinPart.body => _skin.shell.withValues(alpha: 1),
    SkinPart.pattern => _skin.shell2,
    SkinPart.dpad => _skin.dpad,
    SkinPart.buttons =>
      spot.button == PadButton.cUp
          ? _skin.buttons[PadButton.cUp] ?? const Color(0xFFF2C230)
          : spot.button == null
          ? _skin.button
          : _skin.colorOf(spot.button!),
    SkinPart.pills => _skin.pill,
    SkinPart.shoulders => _skin.buttons[PadButton.l] ?? _skin.shoulder,
    SkinPart.tv => _extras.cabinet ?? const Color(0xFF3A342D),
    SkinPart.lights => _extras.light ?? const Color(0xFF35D6FF),
    SkinPart.frame => _skin.bezel,
    SkinPart.letters => _skin.ink,
  };

  RetroSkin _painted(SkinSpot spot, Color c) {
    switch (spot.part) {
      case SkinPart.body:
        return SkinLook.legible(_skin.remade(shell: c));
      case SkinPart.pattern:
        return _skin.remade(shell2: c);
      case SkinPart.dpad:
        return _skin.remade(dpad: c);
      case SkinPart.buttons:
        final b = spot.button;
        if (b != null) return _skin.remade(buttons: {..._skin.buttons, b: c});
        return _skin.remade(
          button: c,
          buttons: {
            for (final e in _skin.buttons.entries)
              if (e.key == PadButton.cUp || e.key == PadButton.l)
                e.key: e.value,
          },
        );
      case SkinPart.pills:
        return _skin.remade(pill: c);
      case SkinPart.shoulders:
        return _skin.remade(buttons: {..._skin.buttons, PadButton.l: c});
      case SkinPart.tv:
        return _skin.remade(extras: _extras.copy(cabinet: (c,)));
      case SkinPart.lights:
        return _skin.remade(extras: _extras.copy(light: (c,)));
      case SkinPart.frame:
        return SkinLook.legible(_skin.remade(bezel: c));
      case SkinPart.letters:
        return _skin.remade(ink: c);
    }
  }

  void _select(SkinSpot spot) {
    final known = _spots.any((s) => s.$1 == spot);
    final next = known ? spot : bodySpot;
    if (next == _spot && _tool == _Tool.colors) return;
    setState(() {
      _spot = next;
      _tool = _Tool.colors;
    });
  }

  Future<void> _rename() async {
    final name = await promptText(
      context,
      'Name Your Skin',
      initial: _skin.name,
      action: 'Done',
    );
    if (name == null || !mounted) return;
    final clean = SkinCode.clean(name, SkinCode.maxName);
    if (clean.isNotEmpty) _change(_skin.remade(name: clean));
  }

  Future<void> _write() async {
    final text = await promptText(
      context,
      'Text on the Console',
      message: 'Up to ${SkinCode.maxText} letters. Leave it empty for none.',
      initial: _skin.text,
      hint: 'Your name',
      action: 'Done',
    );
    if (text == null || !mounted) return;
    _change(_skin.remade(text: SkinCode.clean(text, SkinCode.maxText)));
  }

  Future<void> _close() async {
    // Saving closes the page by itself.
    if (_busy) return;
    final changed = SkinCode.encode(_skin) != SkinCode.encode(_start);
    if (changed &&
        !await confirm(
          context,
          'Discard This Skin?',
          'Your changes are not saved.',
          action: 'Discard',
          destructive: true,
        )) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (_busy) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _picked = null;
      _tool = _Tool.looks;
    });
    final store = StoreScope.read(context);
    final kept = await store.saveSkin(_skin);
    if (_isNew) {
      store.settings.systemSkins[kept.system.name] = kept.id;
      await store.save();
    }
    await WidgetsBinding.instance.endOfFrame;
    await _stage.currentState?.celebrate();
    if (mounted) Navigator.of(context).pop(kept);
  }

  StudioMode get _mode => switch (_tool) {
    _Tool.stickers => StudioMode.stickers,
    _Tool.draw => StudioMode.draw,
    _ => StudioMode.parts,
  };

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (done, _) {
        if (!done) _close();
      },
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.black,
        resizeToAvoidBottomInset: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            StudioBackdrop(skin: _skin),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth > c.maxHeight;
                  final preview = Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: Center(
                      child: StudioPreview(
                        key: _stage,
                        skin: _skin,
                        selected: _spot,
                        onSpot: _select,
                        mode: _mode,
                        wave: _wave,
                        picked: _picked,
                        onPick: (i) => setState(() => _picked = i),
                        onSkin: (s, {required step}) => _change(s, step: step),
                        onTakeBack: () => setState(() {
                          if (_before.isNotEmpty) _skin = _before.removeLast();
                        }),
                        brush: StudioBrush(
                          color: _erase ? null : _ink,
                          size: _brush,
                          mirror: _mirror,
                          fill: _fill && !_erase,
                        ),
                      ),
                    ),
                  );
                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: preview),
                        SizedBox(
                          width: math.min(430, c.maxWidth * 0.54),
                          child: Column(
                            children: [
                              _bar(),
                              const SizedBox(height: 10),
                              Expanded(
                                child: SingleChildScrollView(child: _panel()),
                              ),
                              _dock(),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _bar(),
                      Expanded(child: preview),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Column(children: [_panel(), _dock()]),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
    child: Row(
      children: [
        GlassIconButton(
          symbol: 'xmark',
          fallback: CupertinoIcons.xmark,
          label: 'Close',
          size: 40,
          onTap: _close,
        ),
        const SizedBox(width: 8),
        for (final (symbol, icon, label, steps, go) in [
          (
            'arrow.uturn.backward',
            CupertinoIcons.arrow_uturn_left,
            'Undo',
            _before,
            _undo,
          ),
          (
            'arrow.uturn.forward',
            CupertinoIcons.arrow_uturn_right,
            'Redo',
            _after,
            _redo,
          ),
        ]) ...[
          AnimatedOpacity(
            duration: Motion.fast,
            opacity: steps.isEmpty ? 0.35 : 1,
            child: GlassIconButton(
              symbol: symbol,
              fallback: icon,
              label: label,
              size: 40,
              onTap: go,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Semantics(
            button: true,
            label: 'Name: ${_skin.name}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _rename,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _skin.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: OrbitColors.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      CupertinoIcons.pencil,
                      size: 15,
                      color: OrbitColors.textDim,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        GlassPill(label: 'Save', filled: true, onTap: _save),
      ],
    ),
  );

  void _pickTool(_Tool t) {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tool = t;
      _picked = null;
      if (t == _Tool.colors) _spot ??= bodySpot;
    });
  }

  Widget _dock() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
    child: GlassPanel(
      height: 60,
      radius: 30,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final t in _Tool.values)
            Expanded(
              child: _DockButton(
                tool: t,
                selected: t == _tool,
                onTap: () => _pickTool(t),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _panel() => SizedBox(
    height: 232,
    child: AnimatedSwitcher(
      duration: Motion.normal,
      switchInCurve: Motion.curve,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey((_tool, _tool == _Tool.stickers && _picked != null)),
        child: switch (_tool) {
          _Tool.looks => _looks(),
          _Tool.colors => _colors(),
          _Tool.buttons => _shapes(),
          _Tool.pattern => _patterns(),
          _Tool.finish => _finishes(),
          _Tool.stickers => _picked == null ? _stickers() : _oneSticker(),
          _Tool.draw => _drawing(),
        },
      ),
    ),
  );

  Widget _looks() => ListView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    children: [
      _Tile(
        width: 108,
        label: 'Surprise Me',
        selected: false,
        onTap: _surprise,
        child: const DecoratedBox(
          decoration: BoxDecoration(gradient: OrbitColors.orbitGradient),
          child: Center(
            child: OIcon(
              'dice.fill',
              fallback: CupertinoIcons.shuffle,
              size: 38,
            ),
          ),
        ),
      ),
      for (final look in SkinLook.all)
        _Tile(
          width: 176,
          label: look.name,
          selected: false,
          onTap: () {
            HapticFeedback.selectionClick();
            // Until it has a name of its own, it is called like its look.
            final own = !SkinLook.all.any((l) => l.name == _skin.name);
            _change(
              look.on(_skin).remade(name: own ? null : look.name),
              wave: true,
            );
          },
          child: RepaintBoundary(
            child: RetroSkinPreview(skin: look.on(_skin), radius: 0),
          ),
        ),
    ],
  );

  Widget _finishes() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: _Squares(
      perRow: 3,
      children: [
        for (final f in SkinFinish.values)
          _Tile(
            label: f.label,
            selected: _skin.finish == f,
            onTap: () {
              HapticFeedback.selectionClick();
              _change(_skin.remade(finish: f), wave: true);
            },
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _PlasticPainter(_skin.remade(finish: f)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _patterns() {
    final x = _extras;
    final plain = _skin.pattern == SkinPattern.plain;
    void tune(SkinExtras next) => _extra(next, step: false);
    return Column(
      children: [
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final p in SkinPattern.values)
                _Tile(
                  width: 92,
                  label: p.label,
                  selected: _skin.pattern == p,
                  onTap: () => _print(p),
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _PlasticPainter(_printed(p))),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        IgnorePointer(
          ignoring: plain,
          child: AnimatedOpacity(
            duration: Motion.fast,
            opacity: plain ? 0.3 : 1,
            child: Column(
              children: [
                _Dial(
                  name: 'Size',
                  value:
                      (x.scale - SkinExtras.minScale) /
                      (SkinExtras.maxScale - SkinExtras.minScale),
                  onStart: _keepStep,
                  onChanged: (v) => tune(
                    x.copy(
                      scale:
                          SkinExtras.minScale +
                          v * (SkinExtras.maxScale - SkinExtras.minScale),
                    ),
                  ),
                ),
                _Dial(
                  name: 'Angle',
                  value: x.turn / 357,
                  onStart: _keepStep,
                  onChanged: (v) {
                    final turn = (v * 119).round() * 3;
                    final near = (turn / 45).round() * 45;
                    tune(
                      x.copy(
                        turn: (turn - near).abs() <= 3 ? near % 360 : turn,
                      ),
                    );
                  },
                ),
                _Dial(
                  name: 'Strength',
                  value: x.strength,
                  onStart: _keepStep,
                  onChanged: (v) => tune(x.copy(strength: math.max(0.05, v))),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _shapes() {
    final x = _extras;
    final light = x.light;
    Widget row(List<Widget> tiles) => Expanded(
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: tiles,
      ),
    );
    void set(SkinExtras next) {
      HapticFeedback.selectionClick();
      _extra(next, wave: true);
    }

    return Column(
      children: [
        row([
          for (final b in ButtonShape.values)
            _Tile(
              width: 76,
              label: b.label,
              selected: x.buttons == b,
              onTap: () => set(x.copy(buttons: b)),
              child: CustomPaint(
                painter: _ShapePainter(
                  _skin.button,
                  _skin.shell,
                  (c, r) => b.path(c, r * 0.66),
                ),
              ),
            ),
        ]),
        row([
          for (final d in DpadShape.values)
            _Tile(
              width: 76,
              label: d.label,
              selected: x.dpad == d,
              onTap: () => set(x.copy(dpad: d)),
              child: CustomPaint(
                painter: _ShapePainter(
                  _skin.dpad,
                  _skin.shell,
                  (c, r) => d.path(c, r * 0.5, r * 0.74),
                ),
              ),
            ),
        ]),
        SizedBox(
          height: 46,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Text(
                'Lights',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: OrbitColors.text,
                ),
              ),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    _Off(
                      selected: light == null,
                      onTap: () => set(x.copy(light: (null,))),
                    ),
                    for (final (name, v) in _neon)
                      _Swatch(
                        name: name,
                        color: Color(v),
                        selected: light?.toARGB32() == v,
                        onTap: () => set(x.copy(light: (Color(v),))),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------- stickers

  void _stick(List<SkinSticker> next, {bool step = true}) =>
      _extra(_extras.copy(stickers: next), step: step);

  Future<void> _add(StickerKind kind) async {
    if (_extras.stickers.length >= SkinExtras.maxStickers) {
      await inform(
        context,
        'That Is a Lot of Stickers',
        'A skin has room for ${SkinExtras.maxStickers}. Delete one to add '
            'another.',
      );
      return;
    }
    var text = '';
    if (kind == StickerKind.text) {
      text = await _askText('') ?? '';
      if (text.isEmpty || !mounted) return;
    }
    HapticFeedback.mediumImpact();
    final n = _extras.stickers.length;
    _stick([
      ..._extras.stickers,
      SkinSticker(
        kind,
        // In the middle between the D-pad and the buttons.
        u: 0.5 + (n % 5 - 2) * 0.03,
        v: 1.32 + n % 4 * 0.05,
        size: kind == StickerKind.text ? 0.3 : 0.2,
        color: Color(kind.tint),
        text: text,
      ),
    ]);
    setState(() => _picked = n);
    _stage.currentState?.land();
  }

  Future<String?> _askText(String initial) async {
    final text = await promptText(
      context,
      'Text Sticker',
      message: 'Up to ${SkinCode.maxSticker} letters.',
      initial: initial,
      hint: 'PLAYER 1',
      action: 'Done',
    );
    return text == null ? null : SkinCode.clean(text, SkinCode.maxSticker);
  }

  Widget _stickers() {
    final kinds = StickerKind.values;
    final rows = (kinds.length / 2).ceil();
    return Column(
      children: [
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (var i = 0; i < rows; i++)
                Column(
                  children: [
                    for (final k in kinds.skip(i * 2).take(2))
                      Expanded(
                        child: _Tile(
                          width: 84,
                          label: k.label,
                          selected: false,
                          onTap: () => _add(k),
                          child: ColoredBox(
                            color: const Color(0x1FFFFFFF),
                            child: CustomPaint(painter: _StickerPainter(k)),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        SizedBox(
          height: 26,
          child: Center(
            child: Text(
              _extras.stickers.isEmpty
                  ? 'Tap a sticker to put it on the console'
                  : 'Drag to move, pinch to resize and turn',
              style: const TextStyle(fontSize: 13, color: OrbitColors.textDim),
            ),
          ),
        ),
      ],
    );
  }

  Widget _oneSticker() {
    final all = _extras.stickers;
    final i = _picked!;
    if (i >= all.length) return const SizedBox.shrink();
    final s = all[i];
    void set(SkinSticker next, {bool step = true}) =>
        _stick([...all]..[i] = next, step: step);
    void put(List<SkinSticker> next, int at) {
      HapticFeedback.selectionClick();
      _stick(next);
      setState(() => _picked = at);
    }

    final room = all.length < SkinExtras.maxStickers;
    final hsv = HSVColor.fromColor(s.color);
    return Column(
      children: [
        SizedBox(
          height: 60,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _Act(
                icon: CupertinoIcons.plus,
                label: 'More',
                onTap: () => setState(() => _picked = null),
              ),
              if (s.kind == StickerKind.text) ...[
                _Act(
                  icon: CupertinoIcons.textformat,
                  label: 'Edit Text',
                  onTap: () async {
                    final text = await _askText(s.text);
                    if (text != null && text.isNotEmpty && mounted) {
                      set(s.copy(text: text));
                    }
                  },
                ),
                _Act(
                  icon: CupertinoIcons.textformat_alt,
                  label: s.font.label,
                  onTap: () => set(
                    s.copy(
                      font:
                          StickerFont.values[(s.font.index + 1) %
                              StickerFont.values.length],
                    ),
                  ),
                ),
              ],
              if (room) ...[
                _Act(
                  icon: CupertinoIcons.plus_square_on_square,
                  label: 'Copy',
                  onTap: () => put([
                    ...all,
                    s.copy(
                      u: (s.u + 0.07).clamp(0.0, 1.0),
                      v: (s.v + 0.07).clamp(0.0, 2.0),
                    ),
                  ], all.length),
                ),
                _Act(
                  icon: CupertinoIcons.rectangle_split_3x1,
                  label: 'Mirror',
                  onTap: () => put([
                    ...all,
                    s.copy(
                      u: 1 - s.u,
                      angle: -s.angle,
                      flip: s.kind == StickerKind.text ? null : !s.flip,
                    ),
                  ], all.length),
                ),
              ],
              _Act(
                icon: CupertinoIcons.arrow_right_arrow_left,
                label: 'Flip',
                onTap: () => set(s.copy(flip: !s.flip)),
              ),
              _Act(
                icon: CupertinoIcons.circle_lefthalf_fill,
                label: 'Edge',
                on: s.outline,
                onTap: () => set(s.copy(outline: !s.outline)),
              ),
              _Act(
                icon: CupertinoIcons.arrow_up_to_line,
                label: 'To Front',
                onTap: i == all.length - 1
                    ? null
                    : () => put(
                        [...all]
                          ..removeAt(i)
                          ..add(s),
                        all.length - 1,
                      ),
              ),
              _Act(
                icon: CupertinoIcons.arrow_down_to_line,
                label: 'To Back',
                onTap: i == 0
                    ? null
                    : () => put(
                        [...all]
                          ..removeAt(i)
                          ..insert(0, s),
                        0,
                      ),
              ),
              _Act(
                icon: CupertinoIcons.delete,
                label: 'Delete',
                onTap: () {
                  HapticFeedback.mediumImpact();
                  _stick([...all]..removeAt(i));
                  setState(() => _picked = null);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _palette(s.color, (c) => set(s.copy(color: c))),
        const SizedBox(height: 8),
        _Dial(
          name: 'Size',
          value:
              (s.size - SkinSticker.minSize) /
              (SkinSticker.maxSize - SkinSticker.minSize),
          onStart: _keepStep,
          onChanged: (v) => set(
            s.copy(
              size:
                  SkinSticker.minSize +
                  v * (SkinSticker.maxSize - SkinSticker.minSize),
            ),
            step: false,
          ),
        ),
        _Dial(
          name: 'Angle',
          value: (s.angle / (2 * math.pi)) % 1,
          onStart: _keepStep,
          onChanged: (v) {
            final near = (v * 8).round() / 8;
            set(
              s.copy(
                angle: ((v - near).abs() < 0.012 ? near : v) * 2 * math.pi,
              ),
              step: false,
            );
          },
        ),
        _Dial(
          name: 'Color',
          value: hsv.hue / 360,
          colors: _rainbow,
          thumb: s.color,
          onStart: _keepStep,
          onChanged: (v) => set(
            s.copy(
              color: HSVColor.fromAHSV(
                1,
                math.min(v * 360, 359.9),
                math.max(hsv.saturation, 0.55),
                math.max(hsv.value, 0.45),
              ).toColor(),
            ),
            step: false,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- drawing

  Widget _drawing() {
    final art = _extras.art;
    final empty = art == null || art.isEmpty;
    void tool({bool erase = false, bool fill = false}) {
      HapticFeedback.selectionClick();
      setState(() {
        _erase = erase;
        _fill = fill;
      });
    }

    return Column(
      children: [
        SizedBox(
          height: 60,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _Act(
                icon: CupertinoIcons.pencil,
                label: 'Brush',
                on: !_erase && !_fill,
                onTap: tool,
              ),
              _Act(
                icon: CupertinoIcons.paintbrush,
                label: 'Fill',
                on: _fill && !_erase,
                onTap: () => tool(fill: true),
              ),
              _Act(
                icon: CupertinoIcons.delete_left,
                label: 'Eraser',
                on: _erase,
                onTap: () => tool(erase: true),
              ),
              _Act(
                icon: CupertinoIcons.square_fill,
                iconSize: 8.0 + _brush * 5,
                label: 'Size $_brush',
                onTap: () => setState(() => _brush = _brush % 3 + 1),
              ),
              _Act(
                icon: CupertinoIcons.rectangle_split_3x1,
                label: 'Mirror',
                on: _mirror,
                onTap: () => setState(() => _mirror = !_mirror),
              ),
              _Act(
                icon: CupertinoIcons.delete,
                label: 'Clear',
                onTap: empty
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        _extra(_extras.copy(art: (null,)), wave: true);
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _palette(_erase ? null : _ink, (c) {
          setState(() {
            _ink = c;
            _erase = false;
          });
        }),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _ColorSliders(
            color: _ink,
            onStart: () {},
            onChanged: (c) => setState(() {
              _ink = c;
              _erase = false;
            }),
          ),
        ),
      ],
    );
  }

  /// The colours that are on the skin already, then all others.
  Widget _palette(Color? now, ValueChanged<Color> onPick) {
    final own = <int>{
      for (final c in [_skin.shell, _skin.shell2, _skin.button, _skin.dpad])
        c.withValues(alpha: 1).toARGB32(),
    };
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final (name, v) in [
            for (final v in own) ('From this skin', v),
            for (final s in _swatches)
              if (!own.contains(s.$2)) s,
          ])
            _Swatch(
              name: name,
              color: Color(v),
              selected: now?.toARGB32() == v,
              onTap: () {
                HapticFeedback.selectionClick();
                onPick(Color(v));
              },
            ),
        ],
      ),
    );
  }

  RetroSkin _printed(SkinPattern p) => _skin.remade(
    pattern: p,
    shell2: SkinLook.partner(_skin.shell, _skin.shell2),
  );

  void _print(SkinPattern p) {
    HapticFeedback.selectionClick();
    _change(_printed(p), wave: true);
  }

  Widget _colors() {
    final spots = _spots;
    final spot = spots.any((s) => s.$1 == _spot) ? _spot! : bodySpot;
    final color = _colorOf(spot);
    return Column(
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (s, label) in spots)
                _SpotChip(
                  key: ValueKey(s),
                  label: label,
                  color: _colorOf(s),
                  selected: s == spot,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _spot = s);
                  },
                ),
              if (_skin.hasText)
                _SpotChip(
                  label: _skin.text.isEmpty ? 'Add Text' : '“${_skin.text}”',
                  symbol: CupertinoIcons.textformat,
                  selected: false,
                  onTap: _write,
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (name, v) in _swatches)
                _Swatch(
                  name: name,
                  color: Color(v),
                  selected: color.toARGB32() == v,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _change(_painted(spot, Color(v)), wave: true);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _ColorSliders(
            key: ValueKey(spot),
            color: color,
            onStart: _keepStep,
            onChanged: (c) => _change(_painted(spot, c), step: false),
          ),
        ),
      ],
    );
  }
}

const _neon = [
  ('Pink', 0xFFFF4FA3),
  ('Red', 0xFFFF3B30),
  ('Orange', 0xFFFF8A2A),
  ('Yellow', 0xFFFFE04A),
  ('Green', 0xFF3BFFA5),
  ('Blue', 0xFF35D6FF),
  ('Violet', 0xFFA06BFF),
  ('White', 0xFFFFFFFF),
];

final _rainbow = [
  for (var i = 0; i <= 6; i++)
    HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor(),
];

const _swatches = [
  ('White', 0xFFF7F7F5),
  ('Cream', 0xFFF3E9D2),
  ('Silver', 0xFFB9BFC8),
  ('Gray', 0xFF6B7079),
  ('Graphite', 0xFF2F3238),
  ('Black', 0xFF141417),
  ('Blush', 0xFFF6C3D2),
  ('Pink', 0xFFFF6FB0),
  ('Magenta', 0xFFD9247F),
  ('Red', 0xFFE5343D),
  ('Wine', 0xFF7A1B2C),
  ('Coral', 0xFFFF7F66),
  ('Orange', 0xFFFF7A1F),
  ('Amber', 0xFFFFB020),
  ('Yellow', 0xFFFFD83D),
  ('Lime', 0xFFB4DD3B),
  ('Green', 0xFF32B35A),
  ('Forest', 0xFF1E5A3A),
  ('Mint', 0xFFBFEBD6),
  ('Turquoise', 0xFF19C3C9),
  ('Sky', 0xFF6EC3FF),
  ('Blue', 0xFF2F6BFF),
  ('Navy', 0xFF15275C),
  ('Lavender', 0xFFCDBDF2),
  ('Violet', 0xFF8B5CF6),
  ('Purple', 0xFF4C2A9A),
  ('Brown', 0xFF6E4327),
  ('Gold', 0xFFD9A93A),
];

class _PlasticPainter extends CustomPainter {
  _PlasticPainter(this.skin);
  final RetroSkin skin;

  @override
  void paint(Canvas canvas, Size size) =>
      RetroShellPainter.paintPlastic(canvas, Offset.zero & size, skin);

  @override
  bool shouldRepaint(_PlasticPainter old) => old.skin != skin;
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.color, this.back, this.shape);
  final Color color, back;
  final Path Function(Offset c, double r) shape;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = back);
    final c = size.center(const Offset(0, -1)), r = size.shortestSide / 2;
    canvas
      ..drawPath(
        shape(c.translate(0, 3), r),
        Paint()..color = Color.lerp(color, CupertinoColors.black, 0.5)!,
      )
      ..drawPath(
        shape(c, r),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(color, CupertinoColors.white, 0.22)!, color],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.color != color || old.back != back;
}

class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.kind);
  final StickerKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final text = kind == StickerKind.text;
    SkinSticker(
      kind,
      size: text ? 1 : 0.72,
      color: Color(kind.tint),
      text: 'Aa',
    ).paint(canvas, size.shortestSide);
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.kind != kind;
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.tool,
    required this.selected,
    required this.onTap,
  });
  final _Tool tool;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: tool.label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.normal,
        curve: Motion.curve,
        decoration: BoxDecoration(
          color: selected ? const Color(0x2EFFFFFF) : const Color(0x00FFFFFF),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              tool.icon,
              size: 20,
              color: selected ? const Color(0xFFB896FF) : OrbitColors.text,
            ),
            const SizedBox(height: 3),
            Text(
              tool.label,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: selected ? const Color(0xFFB896FF) : OrbitColors.text,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A small button with a picture and a name.
class _Act extends StatelessWidget {
  const _Act({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on = false,
    this.iconSize = 20,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.35 : 1,
        child: SizedBox(
          width: 66,
          child: Column(
            children: [
              AnimatedContainer(
                duration: Motion.fast,
                width: 54,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(
                    color: const Color(0x33FFFFFF),
                    width: 0.6,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: on
                        ? const [Color(0xFFB08AFF), OrbitColors.glow]
                        : const [Color(0x38FFFFFF), Color(0x1CFFFFFF)],
                  ),
                ),
                child: Icon(icon, size: iconSize, color: OrbitColors.text),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: on ? OrbitColors.text : OrbitColors.textDim,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// No light at all.
class _Off extends StatelessWidget {
  const _Off({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: 'Off',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 46,
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0x24FFFFFF),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? CupertinoColors.white
                    : const Color(0x33FFFFFF),
                width: selected ? 3 : 1,
              ),
            ),
            child: const Icon(
              CupertinoIcons.nosign,
              size: 17,
              color: OrbitColors.text,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A slider with its name in front.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.name,
    required this.value,
    required this.onStart,
    required this.onChanged,
    this.colors = const [Color(0x40FFFFFF), Color(0xB3FFFFFF)],
    this.thumb = CupertinoColors.white,
  });
  final String name;
  final double value;
  final VoidCallback onStart;
  final ValueChanged<double> onChanged;
  final List<Color> colors;
  final Color thumb;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        SizedBox(
          width: 70,
          child: ExcludeSemantics(
            child: Text(
              name,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: OrbitColors.text,
              ),
            ),
          ),
        ),
        Expanded(
          child: _Track(
            label: name,
            value: value.clamp(0.0, 1.0),
            thumb: thumb,
            colors: colors,
            onStart: onStart,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );
}

class _Squares extends StatelessWidget {
  const _Squares({required this.perRow, required this.children});
  final int perRow;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += perRow)
        Expanded(
          child: Row(
            children: [
              for (final c in children.skip(i).take(perRow)) Expanded(child: c),
            ],
          ),
        ),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.width,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: Motion.fast,
                width: double.infinity,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(
                    color: selected
                        ? CupertinoColors.white
                        : const Color(0x00FFFFFF),
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox.expand(child: child),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: selected ? OrbitColors.text : OrbitColors.textDim,
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    ),
  );
}

class _SpotChip extends StatelessWidget {
  const _SpotChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
    this.symbol,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final IconData? symbol;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      // Tapping a part on the console can pick a chip that is out of sight.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: Motion.normal,
          curve: Motion.curve,
        );
      });
    }
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0x3DFFFFFF)
                  : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? CupertinoColors.white
                    : const Color(0x1FFFFFFF),
                width: selected ? 1.2 : 0.5,
              ),
            ),
            child: Row(
              children: [
                if (symbol != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(symbol, size: 16, color: OrbitColors.text),
                  )
                else
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x66FFFFFF)),
                    ),
                  ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: OrbitColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 46,
        child: Center(
          child: AnimatedContainer(
            duration: Motion.fast,
            width: selected ? 42 : 34,
            height: selected ? 42 : 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? CupertinoColors.white
                    : const Color(0x33FFFFFF),
                width: selected ? 3 : 1,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Hue, strength and brightness, each on a track that shows its colours.
class _ColorSliders extends StatefulWidget {
  const _ColorSliders({
    super.key,
    required this.color,
    required this.onStart,
    required this.onChanged,
  });
  final Color color;
  final VoidCallback onStart;
  final ValueChanged<Color> onChanged;

  @override
  State<_ColorSliders> createState() => _ColorSlidersState();
}

class _ColorSlidersState extends State<_ColorSliders> {
  late HSVColor _hsv = HSVColor.fromColor(widget.color);

  @override
  void didUpdateWidget(_ColorSliders old) {
    super.didUpdateWidget(old);
    // Gray and black have no hue of their own: the sliders stay where they are.
    if (_hsv.toColor().toARGB32() != widget.color.toARGB32()) {
      _hsv = HSVColor.fromColor(widget.color);
    }
  }

  void _set(HSVColor v) {
    setState(() => _hsv = v);
    widget.onChanged(v.toColor());
  }

  @override
  Widget build(BuildContext context) {
    final h = _hsv;
    return Column(
      children: [
        _Track(
          label: 'Hue',
          value: h.hue / 360,
          thumb: HSVColor.fromAHSV(1, h.hue, 1, 1).toColor(),
          colors: [
            for (var i = 0; i <= 6; i++)
              HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor(),
          ],
          onStart: widget.onStart,
          onChanged: (v) => _set(h.withHue(math.min(v * 360, 359.9))),
        ),
        _Track(
          label: 'Strength',
          value: h.saturation,
          thumb: h.toColor(),
          colors: [
            h.withSaturation(0).toColor(),
            h.withSaturation(1).toColor(),
          ],
          onStart: widget.onStart,
          onChanged: (v) => _set(h.withSaturation(v)),
        ),
        _Track(
          label: 'Brightness',
          value: h.value,
          thumb: h.toColor(),
          colors: [h.withValue(0).toColor(), h.withValue(1).toColor()],
          onStart: widget.onStart,
          onChanged: (v) => _set(h.withValue(v)),
        ),
      ],
    );
  }
}

class _Track extends StatefulWidget {
  const _Track({
    required this.label,
    required this.value,
    required this.thumb,
    required this.colors,
    required this.onStart,
    required this.onChanged,
  });
  final String label;
  final double value;
  final Color thumb;
  final List<Color> colors;
  final VoidCallback onStart;
  final ValueChanged<double> onChanged;

  @override
  State<_Track> createState() => _TrackState();
}

class _TrackState extends State<_Track> {
  static const _thumb = 28.0;

  double get value => widget.value;

  /// One touch is one step to undo, whether it taps or drags.
  bool _started = false;

  void _go(double v) {
    if (!_started) widget.onStart();
    _started = true;
    widget.onChanged(v);
  }

  void _step(double by) {
    _started = false;
    _go((value + by).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    String percent(double v) => '${(v.clamp(0.0, 1.0) * 100).round()}%';
    return Semantics(
      slider: true,
      label: widget.label,
      value: percent(value),
      increasedValue: percent(value + 0.05),
      decreasedValue: percent(value - 0.05),
      onIncrease: () => _step(0.05),
      onDecrease: () => _step(-0.05),
      child: LayoutBuilder(
        builder: (context, c) {
          final run = c.maxWidth - _thumb;
          double at(Offset p) =>
              ((p.dx - _thumb / 2) / run).clamp(0.0, 1.0).toDouble();
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _go(at(d.localPosition)),
            onTapUp: (_) => _started = false,
            onHorizontalDragStart: (d) => _go(at(d.localPosition)),
            onHorizontalDragUpdate: (d) => _go(at(d.localPosition)),
            onHorizontalDragEnd: (_) => _started = false,
            onHorizontalDragCancel: () => _started = false,
            child: SizedBox(
              height: 38,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 18,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      gradient: LinearGradient(colors: widget.colors),
                      border: Border.all(color: const Color(0x26FFFFFF)),
                    ),
                  ),
                  Positioned(
                    left: run * value,
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: BoxDecoration(
                        color: widget.thumb,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CupertinoColors.white,
                          width: 3,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Color(0x80000000), blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
