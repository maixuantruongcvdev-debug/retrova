import 'dart:math' as math;
import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_themes.dart';
import '../game/controller_pad.dart';
import '../widgets/dialogs.dart';
import '../widgets/motion.dart';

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

String _inUse(OrbitSettings s, GameSystem system) =>
    s.systemSkins[system.name] ?? RetroSkin.classicFor(system).id;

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
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            _Chip(
              label: 'All',
              selected: _system == null,
              onTap: () => setState(() => _system = null),
            ),
            for (final s in _order)
              _Chip(
                label: s.shortName,
                selected: _system == s,
                onTap: () => setState(() => _system = s),
              ),
          ],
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
      for (final s in systems) ..._section(context, s, settings),
      ..._modern(context, settings),
      const SizedBox(height: 18),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: _GlassButton(label: 'Import File', onTap: _importFile),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _GlassButton(label: 'Paste Link', onTap: _pasteLink),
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

  List<Widget> _section(
    BuildContext context,
    GameSystem system,
    OrbitSettings settings,
  ) {
    final skins = RetroSkin.forSystem(system);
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
                  _GlassButton(
                    label: 'Preview',
                    height: 32,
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

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? CupertinoColors.white : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(17),
            border: selected
                ? null
                : Border.all(color: const Color(0x29FFFFFF), width: 0.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? CupertinoColors.black : const Color(0xB3EBEBF5),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.label,
    required this.onTap,
    this.height = 44,
  });
  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: const Color(0x29FFFFFF), width: 0.5),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: OrbitColors.text,
          ),
        ),
      ),
    ),
  );
}

Future<void> openSkinPage(BuildContext context, String id) async {
  final retro = RetroSkin.byId(id);
  final theme = retro == null ? SkinTheme.byId(id) : null;
  if (retro == null && theme == null) return;
  await Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => SkinPage(retro: retro, theme: theme),
    ),
  );
}

class SkinPage extends StatelessWidget {
  const SkinPage({super.key, this.retro, this.theme})
    : assert(retro != null || theme != null);
  final RetroSkin? retro;
  final SkinTheme? theme;

  String get _id => retro?.id ?? theme!.id;
  String get _name => retro?.name ?? theme!.name;
  Uri get _link => retro?.link ?? theme!.link;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.settings;
    final systems = retro != null ? [retro!.system] : _order;
    final inUse = systems.every((sys) => _inUse(s, sys) == _id);
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      navigationBar: sheetPageBar(
        _name,
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => SharePlus.instance.share(
            ShareParams(text: '$_name, a controller skin for Retrova: $_link'),
          ),
          child: const Icon(CupertinoIcons.share, semanticLabel: 'Share'),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            Text(
              retro != null
                  ? '${retro!.era} · by ${retro!.author}'
                  : 'Every system · by ${theme!.author}',
              style: const TextStyle(fontSize: 15, color: OrbitColors.textDim),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 390 / 844,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: retro != null
                        ? RetroPhonePreview(skin: retro!)
                        : ColoredBox(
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
              child: SizedBox(
                width: double.infinity,
                child: AdaptiveButton(
                  enabled: !inUse,
                  onPressed: inUse
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          for (final sys in systems) {
                            s.systemSkins[sys.name] = _id;
                          }
                          await store.save();
                        },
                  label: inUse ? 'In Use' : 'Use This Skin',
                  style: AdaptiveButtonStyle.prominentGlass,
                  color: OrbitColors.glow,
                  size: AdaptiveButtonSize.large,
                ),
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
  });
  final RetroSkin skin;

  /// Shown on the screen instead of a plain colour.
  final Widget? picture;

  /// Makes the buttons work.
  final ValueChanged<Set<PadButton>>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        final k = size.width / 390;
        final padH = size.height * 0.46;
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
          size.height - padH - si.bottom,
        );
        var w = area.width, h = w / aspect;
        if (h > area.height) {
          h = area.height;
          w = h * aspect;
        }
        final screen = Rect.fromLTWH(area.center.dx - w / 2, area.top, w, h);
        final lcd = skin.system == GameSystem.gbc
            ? const Color(0xFF9BBC0F)
            : const Color(0xFF0E1630);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: RetroShellPainter(skin: skin, screen: screen),
              ),
            ),
            Positioned.fromRect(
              rect: screen,
              child: ClipRect(child: picture ?? ColoredBox(color: lcd)),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: padH,
              child: AbsorbPointer(
                absorbing: onChanged == null,
                child: ControllerPad(
                  system: skin.system,
                  landscape: false,
                  opacity: 1,
                  haptics: onChanged != null,
                  theme: skin.id,
                  onChanged: onChanged ?? (_) {},
                  onMenuDown: () {},
                  onMenuUp: () {},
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
