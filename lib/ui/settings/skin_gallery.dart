import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_code.dart';
import '../../skins/skin_looks.dart';
import '../../skins/skin_themes.dart';
import '../game/controller_pad.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass_panel.dart';
import '../widgets/motion.dart';
import '../skins/skin_studio.dart';
import '../skins/studio_preview.dart';

const _dim = Color(0x99EBEBF5);

const _order = [
  GameSystem.gbc,
  GameSystem.gba,
  GameSystem.nes,
  GameSystem.snes,
  GameSystem.genesis,
  GameSystem.n64,
  GameSystem.nds,
];

String _inUse(OrbitSettings s, GameSystem system) => systemSkinId(s, system);

class SkinsShop extends StatelessWidget {
  const SkinsShop({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: _ShopBody(page: true),
    );
  }
}

class SkinGallery extends StatelessWidget {
  const SkinGallery({super.key});

  @override
  Widget build(BuildContext context) => const _ShopBody(page: false);
}

class _ShopBody extends StatefulWidget {
  const _ShopBody({required this.page});
  final bool page;

  @override
  State<_ShopBody> createState() => _ShopBodyState();
}

class _ShopBodyState extends State<_ShopBody> {
  GameSystem? _system;

  GameSystem? _picked;

  Future<void> _use(String id, List<GameSystem> systems) async {
    final store = StoreScope.read(context);
    final s = store.settings;
    if (systems.every((sys) => _inUse(s, sys) == id)) return;
    HapticFeedback.selectionClick();
    for (final sys in systems) {
      s.systemSkins[sys.name] = id;
    }
    setState(() => _picked = systems.length == 1 ? systems.first : _picked);
    await store.save();
  }

  Future<void> _importFile() async {
    final store = StoreScope.read(context);
    final picked = await FilePicker.pickFiles();
    final path = picked.firstOrNull?.path;
    if (path == null || !mounted) return;
    try {
      final skin = await store.skins.import(File(path));
      if (!mounted) return;
      await inform(
        context,
        'Skin Imported',
        '"${skin.name}" is in Settings › Skins › ${skin.system.fullName}.',
      );
    } on FormatException catch (e) {
      if (mounted) await inform(context, 'Could Not Import Skin', e.message);
    }
  }

  Future<void> _create() async {
    final made = await startSkinStudio(context, system: _system);
    if (made != null && mounted) setState(() => _picked = made.system);
  }

  Future<void> _pasteLink() async {
    final text = (await Clipboard.getData('text/plain'))?.text?.trim() ?? '';
    if (!mounted) return;
    final uri = Uri.tryParse(text.split(' ').last);
    if (uri != null && uri.scheme == 'retrova' && uri.host == 'skin') {
      final id = uri.pathSegments.firstOrNull;
      if (id != null) return openSkinPage(context, id);
    }
    await inform(
      context,
      'No Skin Link',
      'Copy a retrova://skin link first, then tap Paste Link.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = StoreScope.of(context).settings;
    final focus = _system ?? _picked ?? GameSystem.gbc;
    final current = _inUse(settings, focus);
    final systems = _system == null ? _order : [_system!];
    final children = <Widget>[
      if (widget.page)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Skins',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: OrbitColors.text,
                  ),
                ),
              ),
              GlassIconButton(
                symbol: 'plus',
                fallback: CupertinoIcons.add,
                label: 'Import a skin',
                onTap: _importFile,
              ),
            ],
          ),
        ),
      const SizedBox(height: 14),
      SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _order.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final s = i == 0 ? null : _order[i - 1];
            return GlassPill(
              label: s?.shortName ?? 'All',
              height: 38,
              selected: _system == s,
              onTap: () => setState(() => _system = s),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      AnimatedSwitcher(
        duration: Motion.normal,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.curveIn,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: Tween(begin: 0.97, end: 1.0).animate(a),
            child: child,
          ),
        ),
        child: _InUseCard(
          key: ValueKey('$current|${focus.name}'),
          skinId: current,
          system: focus,
        ),
      ),
      _StudioCard(onTap: _create),
      ..._made(context, settings),
      for (final s in systems) ..._section(context, s, settings),
      ..._modern(context, settings),
      const SizedBox(height: 18),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: GlassPill(
                label: 'Import File',
                height: 50,
                expand: true,
                onTap: _importFile,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassPill(
                label: 'Paste Link',
                height: 50,
                expand: true,
                onTap: _pasteLink,
              ),
            ),
          ],
        ),
      ),
      SizedBox(height: widget.page ? 120 : 8),
    ];
    if (!widget.page) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }
    return SafeArea(
      bottom: false,
      child: ListView(padding: EdgeInsets.zero, children: children),
    );
  }

  List<Widget> _made(BuildContext context, OrbitSettings settings) {
    final skins = [
      for (final s in StoreScope.of(context).madeSkins.reversed)
        if (_system == null || s.system == _system) s,
    ];
    if (skins.isEmpty) return const [];
    return [
      const _Heading('My Skins'),
      _Grid(
        children: [
          for (final k in skins)
            _SkinCard(
              name: k.name,
              detail: k.era,
              selected: k.id == _inUse(settings, k.system),
              onTap: () => _use(k.id, [k.system]),
              onLongPress: () => openSkinPage(context, k.id),
              preview: RetroSkinPreview(skin: k),
              radius: RetroSkinPreview.radiusOf(k.family),
            ),
        ],
      ),
    ];
  }

  List<Widget> _section(
    BuildContext context,
    GameSystem system,
    OrbitSettings settings,
  ) {
    final skins = RetroSkin.builtIn(system);
    final used = _inUse(settings, system);
    return [
      _Heading(system.fullName),
      _Grid(
        children: [
          for (final k in skins)
            _SkinCard(
              name: k.name,
              detail: k.era,
              selected: k.id == used,
              onTap: () => _use(k.id, [system]),
              onLongPress: () => openSkinPage(context, k.id),
              preview: RetroSkinPreview(skin: k),
              radius: RetroSkinPreview.radiusOf(k.family),
            ),
        ],
      ),
    ];
  }

  List<Widget> _modern(BuildContext context, OrbitSettings settings) {
    final system = _system ?? GameSystem.gba;
    final targets = _system != null ? [_system!] : _order;
    return [
      const _Heading('Retrova Modern'),
      _Grid(
        children: [
          for (final t in SkinTheme.all)
            _SkinCard(
              name: t.name,
              detail: 'Every system',
              selected: targets.every((sys) => _inUse(settings, sys) == t.id),
              onTap: () => _use(t.id, targets),
              onLongPress: () => openSkinPage(context, t.id),
              preview: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _ModernPreview(theme: t, system: system),
              ),
            ),
        ],
      ),
    ];
  }
}

/// The way into Skin Studio: three looks fanned out like cards.
class _StudioCard extends StatelessWidget {
  const _StudioCard({required this.onTap});
  final VoidCallback onTap;

  static final _fan = [
    for (final (look, f) in const [
      ('Love Letter', RetroFamily.advance),
      ('Comic', RetroFamily.snes),
      ('Night Drive', RetroFamily.color),
    ])
      SkinLook.named(look).on(RetroSkin.all.firstWhere((s) => s.family == f)),
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: Semantics(
      button: true,
      label: 'Skin Studio. Design your own controller.',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 150,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF6B3DF0), Color(0xFF2A1480)],
            ),
          ),
          child: Stack(
            children: [
              for (final (i, skin) in _fan.indexed)
                Positioned(
                  right: 74.0 - i * 40,
                  top: 18.0 + (i - 1).abs() * 8,
                  width: 112,
                  height: 118,
                  child: Transform.rotate(
                    angle: (i - 1) * 0.2,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: IgnorePointer(
                        child: RetroSkinPreview(skin: skin, radius: 18),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 18,
                top: 0,
                bottom: 0,
                width: 150,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Skin Studio',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Design your own',
                      style: TextStyle(fontSize: 14, color: Color(0xCCFFFFFF)),
                    ),
                    const SizedBox(height: 12),
                    GlassPill(label: 'Create', height: 38, onTap: onTap),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: OrbitColors.text,
      ),
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      crossAxisCount: math.max(2, c.maxWidth ~/ 240),
      mainAxisSpacing: 16,
      crossAxisSpacing: 14,
      childAspectRatio: 1.08,
      children: children,
    ),
  );
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({
    required this.name,
    required this.detail,
    required this.selected,
    required this.onTap,
    required this.preview,
    this.onLongPress,
    this.radius = const BorderRadius.all(Radius.circular(16)),
  });
  final String name;
  final String detail;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  final VoidCallback? onLongPress;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$name skin',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: AbsorbPointer(child: preview)),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: Motion.fast,
                        curve: Motion.curve,
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(
                            color: selected
                                ? OrbitColors.glow
                                : const Color(0x00000000),
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: HudSlot(
                      from: Offset.zero,
                      duration: Motion.fast,
                      child: selected
                          ? const DecoratedBox(
                              decoration: BoxDecoration(
                                color: CupertinoColors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(3),
                                child: Icon(
                                  CupertinoIcons.checkmark,
                                  size: 13,
                                  color: CupertinoColors.black,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: OrbitColors.text,
              ),
            ),
            Text(detail, style: const TextStyle(fontSize: 12, color: _dim)),
          ],
        ),
      ),
    );
  }
}

class _InUseCard extends StatelessWidget {
  const _InUseCard({super.key, required this.skinId, required this.system});
  final String skinId;
  final GameSystem system;

  @override
  Widget build(BuildContext context) {
    final retro = RetroSkin.byId(skinId);
    final modern = retro == null ? SkinTheme.byName(skinId) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 150,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x1AFFFFFF), width: 0.5),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 150,
              height: 100,
              child: AbsorbPointer(
                child: retro != null
                    ? RetroSkinPreview(skin: retro)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _ModernPreview(theme: modern!, system: system),
                      ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'IN USE',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: Color(0xFFB896FF),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    retro?.name ?? modern!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: OrbitColors.text,
                    ),
                  ),
                  Text(
                    system.shortName,
                    style: const TextStyle(fontSize: 13, color: _dim),
                  ),
                  const SizedBox(height: 8),
                  GlassPill(
                    label: 'Preview',
                    height: 36,
                    onTap: () => openSkinPage(context, skinId),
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

Future<void> openSkinPage(BuildContext context, String id) async {
  // A skin somebody made travels inside its link.
  final sent = SkinCode.decode(id);
  final retro = sent ?? RetroSkin.byId(id);
  final theme = retro == null ? SkinTheme.byId(id) : null;
  if (retro == null && theme == null) {
    if (id.startsWith(SkinCode.prefix)) {
      await inform(
        context,
        'Could Not Open Skin',
        'The link is damaged, or it was made with a newer version of Retrova.',
      );
    }
    return;
  }
  await Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => SkinPage(retro: retro, theme: theme),
    ),
  );
}

class SkinPage extends StatefulWidget {
  const SkinPage({super.key, this.retro, this.theme})
    : assert(retro != null || theme != null);

  /// Without an id, it was sent by somebody and is not kept yet.
  final RetroSkin? retro;
  final SkinTheme? theme;

  @override
  State<SkinPage> createState() => _SkinPageState();
}

class _SkinPageState extends State<SkinPage> {
  final _picture = GlobalKey();
  late RetroSkin? _retro = widget.retro;

  SkinTheme? get theme => widget.theme;
  String get _id => _retro?.id ?? theme!.id;
  String get _name => _retro?.name ?? theme!.name;
  Uri get _link => _retro?.link ?? theme!.link;
  bool get _made => _retro?.made ?? false;
  bool get _sent => _made && _id.isEmpty;

  Future<void> _shareLink() => SharePlus.instance.share(
    ShareParams(text: '$_name, a controller skin for Retrova: $_link'),
  );

  Future<void> _sharePicture() async {
    final box =
        _picture.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (box == null) return;
    final image = await box.toImage(pixelRatio: 1080 / box.size.width);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null || !mounted) return;
    final dir = StoreScope.read(context).exportsDir;
    final file = File('${dir.path}/Retrova Skin.png');
    await file.writeAsBytes(png.buffer.asUint8List(), flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  Future<void> _edit(RetroSkin from) async {
    final kept = await openSkinStudio(context, from);
    if (kept != null && mounted) setState(() => _retro = kept);
  }

  Future<void> _more() async {
    final store = StoreScope.read(context);
    final skin = _retro!;
    final picked = await showActionSheet(
      context,
      title: _name,
      actions: const [
        SheetAction('link', 'Share Link'),
        SheetAction('picture', 'Share Picture'),
        SheetAction('copy', 'Duplicate'),
        SheetAction('delete', 'Delete', destructive: true),
      ],
    );
    if (!mounted) return;
    switch (picked) {
      case 'link':
        await _shareLink();
      case 'picture':
        await _sharePicture();
      case 'copy':
        final copy = await store.saveSkin(
          skin.remade(
            id: '',
            name: SkinCode.clean('${skin.name} 2', SkinCode.maxName),
          ),
        );
        if (mounted) setState(() => _retro = copy);
      case 'delete':
        final sure = await confirm(
          context,
          'Delete "$_name"?',
          'Games that use it go back to the standard skin.',
          action: 'Delete',
          destructive: true,
        );
        if (!sure || !mounted) return;
        Navigator.of(context).pop();
        await store.deleteSkin(skin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.settings;
    final retro = _retro;
    final systems = retro != null ? [retro.system] : _order;
    final inUse = systems.every((sys) => _inUse(s, sys) == _id);
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: sheetPageBar(
        _name,
        trailing: _sent
            ? null
            : GlassIconButton(
                key: ValueKey(_made),
                symbol: _made ? 'ellipsis' : 'square.and.arrow.up',
                fallback: _made
                    ? CupertinoIcons.ellipsis
                    : CupertinoIcons.share,
                label: _made ? 'More' : 'Share',
                iconSize: 17,
                onTap: _made ? _more : _shareLink,
              ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            Text(
              _sent
                  ? '${retro!.era} · made in Skin Studio'
                  : retro != null
                  ? '${retro.era} · by ${retro.author}'
                  : 'Every system · by ${theme!.author}',
              style: const TextStyle(fontSize: 15, color: OrbitColors.textDim),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: retro != null
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: FittedBox(
                          child: RepaintBoundary(
                            key: _picture,
                            child: SizedBox(
                              width: StudioPreview.size.width + 60,
                              height: StudioPreview.size.height + 60,
                              child: ColoredBox(
                                color: CupertinoColors.black,
                                child: Center(
                                  child: SizedBox.fromSize(
                                    size: StudioPreview.size,
                                    child: StudioPreview(skin: retro),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    : AspectRatio(
                        aspectRatio: 390 / 844,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: ColoredBox(
                            color: CupertinoColors.black,
                            child: Column(
                              children: [
                                const Spacer(),
                                Expanded(
                                  child: _ModernPreview(
                                    theme: theme!,
                                    system: GameSystem.snes,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Row(
                children: [
                  if (retro != null && !_sent) ...[
                    Expanded(
                      child: GlassPill(
                        label: _made ? 'Edit' : 'Customize',
                        height: 52,
                        expand: true,
                        onTap: () => _edit(retro),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: GlassPill(
                      filled: true,
                      expand: true,
                      height: 52,
                      onTap: _sent
                          ? () async {
                              HapticFeedback.selectionClick();
                              final kept = await store.saveSkin(retro!);
                              if (mounted) setState(() => _retro = kept);
                            }
                          : inUse
                          ? null
                          : () async {
                              HapticFeedback.selectionClick();
                              for (final sys in systems) {
                                s.systemSkins[sys.name] = _id;
                              }
                              await store.save();
                            },
                      label: _sent
                          ? 'Add to My Skins'
                          : inUse
                          ? 'In Use'
                          : 'Use Skin',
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

class RetroPhonePreview extends StatelessWidget {
  const RetroPhonePreview({
    super.key,
    required this.skin,
    this.picture,
    this.onChanged,
    this.padOpacity = 1,
  });
  final RetroSkin skin;

  /// Shown on the screen instead of a plain colour.
  final Widget? picture;

  /// Makes the buttons work.
  final ValueChanged<Set<PadButton>>? onChanged;

  /// Less than 1 shows the body behind the buttons.
  final double padOpacity;

  /// The N64 has more buttons than fit into the usual share.
  static double padOf(RetroSkin skin, Size size) =>
      size.height * (skin.family == RetroFamily.n64 ? 0.58 : 0.46);

  static Rect screenOf(RetroSkin skin, Size size) {
    final k = size.width / 390;
    final si = skin.screenInsets * k;
    final aspect = switch (skin.system) {
      GameSystem.gbc => 160 / 144,
      GameSystem.gba => 240 / 160,
      GameSystem.nds => 256 / 384,
      _ => 4 / 3,
    };
    final area = Rect.fromLTRB(
      si.left,
      si.top + 8 * k,
      size.width - si.right,
      size.height - padOf(skin, size) - si.bottom,
    );
    var w = area.width, h = w / aspect;
    if (h > area.height) {
      h = area.height;
      w = h * aspect;
    }
    return Rect.fromLTWH(area.center.dx - w / 2, area.top, w, h);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final padH = padOf(skin, size);
        final screen = screenOf(skin, size);
        final lcd = skin.system == GameSystem.gbc
            ? const Color(0xFF9BBC0F)
            : const Color(0xFF0E1630);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: RetroShellPainter(
                  skin: skin,
                  screen: screen,
                  deckTop: size.height - padH,
                ),
              ),
            ),
            Positioned.fromRect(
              rect: screen,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(skin.tv ? 20 : 0),
                child: CustomPaint(
                  foregroundPainter: skin.tv ? const CrtGlassPainter() : null,
                  child: picture ?? ColoredBox(color: lcd),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: padH,
              child: AbsorbPointer(
                absorbing: onChanged == null,
                child: AnimatedOpacity(
                  duration: Motion.normal,
                  opacity: padOpacity,
                  child: ControllerPad(
                    system: skin.system,
                    landscape: false,
                    opacity: 1,
                    haptics: onChanged != null,
                    theme: skin.id,
                    skin: skin,
                    onChanged: onChanged ?? (_) {},
                    onMenuDown: () {},
                    onMenuUp: () {},
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ModernPreview extends StatelessWidget {
  const _ModernPreview({required this.theme, required this.system});
  final SkinTheme theme;
  final GameSystem system;

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: ColoredBox(
        color: CupertinoColors.black,
        child: ControllerPad(
          system: system,
          landscape: false,
          opacity: 1,
          haptics: false,
          theme: theme.id,
          onChanged: (_) {},
          onMenuDown: () {},
          onMenuUp: () {},
        ),
      ),
    );
  }
}
