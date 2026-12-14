import 'dart:async';
import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:orbit_cores/orbit_cores.dart' show GamePads;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app_info.dart';
import '../../core/achievements.dart';
import '../../core/external_input.dart';
import '../../core/gb_palettes.dart';
import '../../platform/cloud_auth.dart';
import '../../platform/cloud_sync.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../skins/controller_skin.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_store.dart';
import '../game/controller_pad.dart';
import '../game/screen_filter.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';
import 'skin_gallery.dart';
import '../../ui/widgets/orbit_sheet.dart';
import '../guide/guide_screen.dart';
import '../widgets/motion.dart';

part 'controls_page.dart';
part 'filters_page.dart';

void _set(BuildContext context, void Function(OrbitSettings s) change) {
  final store = StoreScope.read(context);
  change(store.settings);
  store.save();
}

void _push(BuildContext context, Widget page) {
  final split = _SplitScope.maybeOf(context);
  if (split != null) return split.show(page);
  Navigator.of(context).push(CupertinoPageRoute(builder: (_) => page));
}

bool _shown(BuildContext context, Type page) =>
    _SplitScope.maybeOf(context)?.shown == page;

class SettingsHome extends StatelessWidget {
  const SettingsHome({super.key, this.scrollController});
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (c.maxWidth >= 900) return const _SettingsSplit();
      final list = SettingsScreen(scrollController: scrollController);
      if (c.maxWidth <= 720) return list;
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: 720, child: list),
      );
    },
  );
}

class _SettingsSplit extends StatefulWidget {
  const _SettingsSplit();

  @override
  State<_SettingsSplit> createState() => _SettingsSplitState();
}

class _SettingsSplitState extends State<_SettingsSplit> {
  final _detail = GlobalKey<NavigatorState>();
  Type _shown = ControllersPage;

  void show(Widget page) {
    if (page.runtimeType == _shown) {
      _detail.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _shown = page.runtimeType);
    _detail.currentState?.pushAndRemoveUntil(_fade(page), (_) => false);
  }

  static Route<void> _fade(Widget page) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
  );

  @override
  Widget build(BuildContext context) {
    final list = MediaQuery.sizeOf(context).width >= 1200 ? 400.0 : 360.0;
    return Row(
      children: [
        SizedBox(
          width: list,
          child: _SplitScope(
            state: this,
            shown: _shown,
            child: const SettingsScreen(),
          ),
        ),
        const ColoredBox(
          color: Color(0x26FFFFFF),
          child: SizedBox(width: 0.5, height: double.infinity),
        ),
        Expanded(
          child: ClipRect(
            child: Navigator(
              key: _detail,
              onGenerateRoute: (_) => _fade(const ControllersPage()),
            ),
          ),
        ),
      ],
    );
  }
}

class _SplitScope extends InheritedWidget {
  const _SplitScope({
    required this.state,
    required this.shown,
    required super.child,
  });
  final _SettingsSplitState state;
  final Type shown;

  void show(Widget page) => state.show(page);

  static _SplitScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SplitScope>();

  @override
  bool updateShouldNotify(_SplitScope old) => old.shown != shown;
}

const _dim = TextStyle(color: OrbitColors.textDim, fontSize: 16);
const _chevron = OIcon(
  'chevron.right',
  fallback: CupertinoIcons.chevron_forward,
  size: 13,
  color: CupertinoColors.systemGrey,
);
const _checkmark = OIcon(
  'checkmark',
  fallback: CupertinoIcons.checkmark_alt,
  size: 16,
  color: OrbitColors.glow,
);

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children, this.trailing});
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: CupertinoUserInterfaceLevel(
        data: CupertinoUserInterfaceLevelData.base,
        child: ListView(
          padding: const EdgeInsets.only(top: 18, bottom: 120),
          children: [
            _LargeTitle(
              title,
              leading: const SheetBackButton(),
              trailing: trailing,
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

AdaptiveListTile _nav(
  BuildContext context,
  String title,
  String symbol,
  IconData fallback,
  Widget page, {
  String? value,
}) {
  return AdaptiveListTile(
    leading: SettingsIcon(symbol, fallback),
    title: Text(title),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null) Text(value, style: _dim),
        const SizedBox(width: 6),
        _chevron,
      ],
    ),
    onTap: () => _push(context, page),
  );
}

AdaptiveListTile _toggle(
  String title,
  bool value,
  ValueChanged<bool> onChanged, {
  String? symbol,
  IconData? fallback,
}) {
  return AdaptiveListTile(
    leading: symbol == null ? null : SettingsIcon(symbol, fallback!),
    title: Text(title),
    trailing: AdaptiveSwitch(
      value: value,
      onChanged: onChanged,
      activeColor: OrbitColors.glow,
    ),
  );
}

AdaptiveListTile _check(
  String title,
  bool selected,
  VoidCallback onTap, {
  String? subtitle,
}) {
  return AdaptiveListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: selected ? _checkmark : null,
    onTap: onTap,
  );
}

Future<void> openSettings(BuildContext context) => showOrbitSheet<void>(
  context: context,
  useNestedNavigation: true,
  fullWidth: true,
  scrollableBuilder: (_, controller) =>
      SettingsHome(scrollController: controller),
);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.scrollController});
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    final ra = RetroAchievements.instance.username;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.only(top: 18, bottom: 120),
        children: [
          _LargeTitle('Settings', trailing: const SheetCloseButton()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: OrbitCard(
              onTap: () => _push(context, const AboutPage()),
              radius: 26,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset(
                      'assets/icons/${s.appIcon}.png',
                      width: 62,
                      height: 62,
                      errorBuilder: (_, _, _) => Image.asset(
                        'assets/icons/Retrova.png',
                        width: 62,
                        height: 62,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Retrova',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: CupertinoColors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ra == null
                              ? 'Version 1.0${sourceCodeUrl.isEmpty ? '' : ' · Open source'}'
                              : 'Playing as $ra',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, color: Kit.dim),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 14,
                    color: Kit.faint,
                  ),
                ],
              ),
            ),
          ),
          const KitLabel('Play'),
          KitGroup(
            children: [
              KitRow(
                symbol: 'gamecontroller.fill',
                fallback: CupertinoIcons.game_controller_solid,
                title: 'Controllers',
                value: s.controllers[1] ?? 'None',
                onTap: () => _push(context, const ControllersPage()),
                selected: _shown(context, ControllersPage),
              ),
              KitRow(
                symbol: 'paintpalette.fill',
                fallback: CupertinoIcons.paintbrush_fill,
                title: 'Controller Look',
                value: s.systemSkins.isEmpty ? 'Classic' : 'Custom',
                onTap: () => _push(context, const SkinsPage()),
                selected: _shown(context, SkinsPage),
              ),
              KitRow(
                symbol: 'hand.tap.fill',
                fallback: CupertinoIcons.hand_draw_fill,
                title: 'Touch & Haptics',
                value: s.buttonHaptics ? 'Haptics on' : 'Haptics off',
                onTap: () => _push(context, const TouchPage()),
                selected: _shown(context, TouchPage),
              ),
              KitRow(
                symbol: 'airplayvideo',
                fallback: CupertinoIcons.tv_fill,
                title: 'Display & AirPlay',
                value: s.screenFilter == 'Off' ? 'Era look' : s.screenFilter,
                onTap: () => _push(context, const VideoPage()),
                selected: _shown(context, VideoPage),
              ),
              KitRow(
                symbol: 'speaker.wave.2.fill',
                fallback: CupertinoIcons.speaker_2_fill,
                title: 'Audio',
                onTap: () => _push(context, const AudioPage()),
                selected: _shown(context, AudioPage),
              ),
              KitRow(
                symbol: 'cpu.fill',
                fallback: CupertinoIcons.cube_box_fill,
                title: 'Cores',
                value: '${GameSystem.values.length} systems',
                onTap: () => _push(context, const CoresPage()),
                selected: _shown(context, CoresPage),
              ),
            ],
          ),
          const KitLabel('Yours'),
          KitGroup(
            children: [
              KitRow(
                symbol: 'icloud.fill',
                fallback: CupertinoIcons.cloud_fill,
                title: 'Sync',
                value: SyncPage.summary(s),
                onTap: () => _push(context, const SyncPage()),
                selected: _shown(context, SyncPage),
              ),
              KitRow(
                symbol: 'trophy.fill',
                fallback: CupertinoIcons.rosette,
                title: 'RetroAchievements',
                value: ra,
                onTap: () => _push(context, const AchievementsPage()),
                selected: _shown(context, AchievementsPage),
              ),
              KitRow(
                symbol: 'app.gift.fill',
                fallback: CupertinoIcons.app_fill,
                title: 'App Icon',
                value: s.appIcon,
                onTap: () => _push(context, const AppIconPage()),
                selected: _shown(context, AppIconPage),
              ),
            ],
          ),
          const KitLabel('More'),
          KitGroup(
            children: [
              KitRow(
                symbol: 'square.grid.2x2.fill',
                fallback: CupertinoIcons.square_grid_2x2_fill,
                title: 'Library & Menus',
                onTap: () => _push(context, const ExtrasPage()),
                selected: _shown(context, ExtrasPage),
              ),
              KitRow(
                symbol: 'wrench.and.screwdriver.fill',
                fallback: CupertinoIcons.wrench_fill,
                title: 'Advanced',
                onTap: () => _push(context, const AdvancedPage()),
                selected: _shown(context, AdvancedPage),
              ),
              KitRow(
                symbol: 'flask.fill',
                fallback: CupertinoIcons.lab_flask_solid,
                title: 'Labs',
                onTap: () => _push(context, const LabsPage()),
                selected: _shown(context, LabsPage),
              ),
              KitRow(
                symbol: 'book.fill',
                fallback: CupertinoIcons.book_fill,
                title: 'How to Use Retrova',
                onTap: () => _push(context, const GuideScreen()),
                selected: _shown(context, GuideScreen),
              ),
              KitRow(
                symbol: 'info.circle.fill',
                fallback: CupertinoIcons.info_circle_fill,
                title: 'About Retrova',
                onTap: () => _push(context, const AboutPage()),
                selected: _shown(context, AboutPage),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LargeTitle extends StatelessWidget {
  const _LargeTitle(this.title, {this.leading, this.trailing});
  final String title;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null || trailing != null)
          Row(children: [?leading, const Spacer(), ?trailing]),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: CupertinoColors.white,
            ),
          ),
        ),
      ],
    ),
  );
}

class ControllersPage extends StatelessWidget {
  const ControllersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    final pads = [for (var i = 0; i < GamePads.count; i++) GamePads.name(i)];
    return _Page(
      title: 'Controllers',
      children: [
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Pair Bluetooth controllers in the Settings app; they show up here automatically. '
            'Keyboards: arrows, Z X A S, Q W, Return for Start, Space for Select, Esc for the menu.',
          ),
          children: [
            for (final p in [1, 2, 3, 4])
              AdaptiveListTile(
                leading: const SettingsIcon(
                  'person.fill',
                  CupertinoIcons.person_fill,
                ),
                title: Text('Player $p'),
                trailing: ChoiceButton<String>(
                  title: 'Player $p',
                  label: s.controllers[p] ?? 'None',
                  items: [
                    Choice('None', 'None', selected: s.controllers[p] == null),
                    for (final name in ['Touch Screen', 'Keyboard', ...pads])
                      Choice(name, name, selected: s.controllers[p] == name),
                  ],
                  onSelected: (value) => _set(
                    context,
                    (s) => value == 'None'
                        ? s.controllers.remove(p)
                        : s.controllers[p] = value,
                  ),
                ),
              ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          children: [
            _nav(
              context,
              'Customize Controls',
              'slider.horizontal.3',
              CupertinoIcons.slider_horizontal_3,
              const CustomizeControlsPage(),
            ),
          ],
        ),
      ],
    );
  }
}

class SkinsPage extends StatelessWidget {
  const SkinsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Skins',
      children: [
        const SkinGallery(),
        AdaptiveFormSection.insetGrouped(
          header: const Text('LANDSCAPE OPACITY'),
          footer: const Text(
            'How see-through the buttons are when they sit on top of the game.',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const OIcon(
                    'circle.lefthalf.filled',
                    fallback: CupertinoIcons.circle_lefthalf_fill,
                    size: 18,
                    color: CupertinoColors.systemGrey,
                  ),
                  Expanded(
                    child: CupertinoSlider(
                      value: s.skinOpacity,
                      min: 0.15,
                      max: 1,
                      activeColor: OrbitColors.glow,
                      onChanged: (v) => _set(context, (s) => s.skinOpacity = v),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${(s.skinOpacity * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: _dim,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('SYSTEMS'),
          footer: const Text(
            'Pick a skin for each system and orientation, or import .manicskin files.',
          ),
          children: [
            for (final sys in CoresPage.order)
              AdaptiveListTile(
                title: Text(sys.fullName),
                trailing: _chevron,
                onTap: () => _push(context, SystemSkinsPage(system: sys)),
              ),
          ],
        ),
      ],
    );
  }
}

String _skinKey(GameSystem system, bool landscape) =>
    '${system.name}.${landscape ? 'landscape' : 'portrait'}';

Widget _orbitPad(BuildContext context, GameSystem system, bool landscape) {
  final s = StoreScope.of(context).settings;
  final pad = AbsorbPointer(
    child: ControllerPad(
      system: system,
      landscape: landscape,
      opacity: landscape ? s.skinOpacity : 1,
      haptics: false,
      theme: s.systemSkins[system.name] ?? RetroSkin.classicFor(system).id,
      onChanged: (_) {},
      onMenuDown: () {},
      onMenuUp: () {},
    ),
  );
  return AspectRatio(
    aspectRatio: landscape ? 2.1 : 0.95,
    child: landscape
        ? ColoredBox(color: CupertinoColors.black, child: pad)
        : pad,
  );
}

Widget _skinArt(ControllerSkin skin, bool landscape) {
  final rep = skin.forOrientation(landscape: landscape)!;
  return AspectRatio(
    aspectRatio: rep.mappingSize.aspectRatio,
    child: ColoredBox(
      color: CupertinoColors.black,
      child: Image.file(
        File(SkinStore.imagePath(skin, rep.image)),
        fit: BoxFit.fill,
      ),
    ),
  );
}

class SystemSkinsPage extends StatelessWidget {
  const SystemSkinsPage({super.key, required this.system});
  final GameSystem system;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    Widget current(bool landscape) {
      final skin = store.skinFor(system, landscape: landscape);
      return GestureDetector(
        onTap: () => _push(
          context,
          SkinPickerPage(system: system, landscape: landscape),
        ),
        child: skin == null
            ? _orbitPad(context, system, landscape)
            : _skinArt(skin, landscape),
      );
    }

    return _Page(
      title: system.shortName,
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('PORTRAIT'),
          children: [current(false)],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('LANDSCAPE'),
          children: [current(true)],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('WITH A CONTROLLER'),
          footer: const Text(
            'Used instead while a game controller is connected. A game can pick its own in Game Settings.',
          ),
          children: [
            for (final landscape in [false, true])
              AdaptiveListTile(
                title: Text(landscape ? 'Landscape' : 'Portrait'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      store.skins
                              .byId(
                                store.settings.controllerSkins[_skinKey(
                                  system,
                                  landscape,
                                )],
                              )
                              ?.name ??
                          'Screen Only',
                      style: _dim,
                    ),
                    const SizedBox(width: 6),
                    _chevron,
                  ],
                ),
                onTap: () => _push(
                  context,
                  SkinPickerPage(
                    system: system,
                    landscape: landscape,
                    controller: true,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class SkinPickerPage extends StatefulWidget {
  const SkinPickerPage({
    super.key,
    required this.system,
    required this.landscape,
    this.controller = false,
  });
  final GameSystem system;
  final bool landscape;

  final bool controller;

  @override
  State<SkinPickerPage> createState() => _SkinPickerPageState();
}

class _SkinPickerPageState extends State<SkinPickerPage> {
  bool _busy = false;

  Map<String, String> _map(OrbitSettings s) =>
      widget.controller ? s.controllerSkins : s.customSkins;

  Future<void> _import() async {
    final store = StoreScope.read(context);
    final picked = await FilePicker.pickFiles();
    final path = picked.firstOrNull?.path;
    if (path == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final skin = await store.skins.import(File(path));
      if (!mounted) return;
      if (skin.system != widget.system) {
        await inform(
          context,
          'Imported',
          '"${skin.name}" is a ${skin.system.fullName} skin. Find it under that system.',
        );
      } else if (skin.forOrientation(landscape: widget.landscape) != null) {
        _set(
          context,
          (s) => _map(s)[_skinKey(widget.system, widget.landscape)] = skin.id,
        );
      }
    } on FormatException catch (e) {
      if (mounted) await inform(context, 'Could Not Import Skin', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(ControllerSkin skin) async {
    final store = StoreScope.read(context);
    final ok = await confirm(
      context,
      'Delete "${skin.name}"?',
      'It will be removed from every system and orientation.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    _set(context, (s) {
      s.customSkins.removeWhere((_, id) => id == skin.id);
      s.controllerSkins.removeWhere((_, id) => id == skin.id);
    });
    await store.skins.delete(skin);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final key = _skinKey(widget.system, widget.landscape);
    final chosen = _map(store.settings)[key];
    Widget option(
      String title,
      Widget preview,
      bool selected,
      VoidCallback onTap, {
      VoidCallback? onLongPress,
    }) {
      return AdaptiveFormSection.insetGrouped(
        header: Row(
          children: [
            Expanded(child: Text(title)),
            if (selected) _checkmark,
          ],
        ),
        children: [
          GestureDetector(
            onTap: onTap,
            onLongPress: onLongPress,
            child: preview,
          ),
        ],
      );
    }

    return _Page(
      title: widget.controller ? 'With a Controller' : 'Controller Skins',
      trailing: _busy
          ? const CupertinoActivityIndicator()
          : CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _import,
              child: const Icon(CupertinoIcons.add),
            ),
      children: [
        option(
          widget.controller ? 'Screen Only' : 'Retrova Retro',
          widget.controller
              ? const _ScreenOnlyPreview()
              : _orbitPad(context, widget.system, widget.landscape),
          chosen == null,
          () => _set(context, (s) => _map(s).remove(key)),
        ),
        for (final skin in store.skins.forSystem(
          widget.system,
          landscape: widget.landscape,
        ))
          option(
            skin.name,
            _skinArt(skin, widget.landscape),
            chosen == skin.id,
            () => _set(context, (s) => _map(s)[key] = skin.id),
            onLongPress: () => _remove(skin),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(
            'Tap + to import a skin. Press and hold a skin to delete it.',
            style: TextStyle(color: OrbitColors.textDim, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _ScreenOnlyPreview extends StatelessWidget {
  const _ScreenOnlyPreview();

  @override
  Widget build(BuildContext context) => Container(
    height: 120,
    alignment: Alignment.center,
    color: OrbitColors.spaceRaised,
    child: const Text(
      'Just the game screen. Touch and hold it to move it.',
      style: TextStyle(color: OrbitColors.textDim, fontSize: 14),
    ),
  );
}

class TouchPage extends StatelessWidget {
  const TouchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Touch & Haptics',
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('HAPTICS'),
          footer: const Text(
            'A light tap of feedback whenever an on-screen control is pressed.',
          ),
          children: [
            _toggle(
              'Buttons',
              s.buttonHaptics,
              (v) => _set(context, (s) => s.buttonHaptics = v),
            ),
            _toggle(
              'Analog Stick',
              s.stickHaptics,
              (v) => _set(context, (s) => s.stickHaptics = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('MENU SHORTCUTS'),
          footer: const Text(
            'While holding MENU:\nSwipe sideways – fast forward on/off\nDouble-tap – quick save\nTouch and hold – quick load',
          ),
          children: [
            _toggle(
              'MENU Shortcuts',
              s.menuGestures,
              (v) => _set(context, (s) => s.menuGestures = v),
            ),
          ],
        ),
      ],
    );
  }
}

class AudioPage extends StatelessWidget {
  const AudioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Audio',
      children: [
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Mute games whenever your iPhone is in Silent Mode.',
          ),
          children: [
            _toggle(
              'Follow Silent Mode',
              s.respectSilentMode,
              (v) => _set(context, (s) => s.respectSilentMode = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Keep music or podcasts from other apps playing alongside the game.',
          ),
          children: [
            _toggle(
              'Mix with Other Audio',
              s.mixWithOthers,
              (v) => _set(context, (s) {
                s.mixWithOthers = v;
                if (v) s.pauseOthers = false;
              }),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Stop audio from other apps when a game starts. With both off, other audio is turned down while you play.',
          ),
          children: [
            _toggle(
              'Pause Other Audio',
              s.pauseOthers,
              (v) => _set(context, (s) {
                s.pauseOthers = v;
                if (v) s.mixWithOthers = false;
              }),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'DS games hear your iPhone\'s microphone, for games you blow into or talk to. It records only while a DS game is playing.',
          ),
          children: [
            _toggle(
              'DS Microphone',
              s.dsMicrophone,
              (v) => _set(context, (s) => s.dsMicrophone = v),
            ),
          ],
        ),
      ],
    );
  }
}

class VideoPage extends StatelessWidget {
  const VideoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Display & AirPlay',
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('AIRPLAY'),
          footer: const Text(
            'Fill the TV stretches the game to the full height of the screen; '
            'off keeps pixels sharp at a whole-number size. Main Screen Only '
            'shows a DS game\'s top screen on the TV and its touch screen on '
            'your iPhone.',
          ),
          children: [
            _toggle(
              'Fill the TV',
              s.airplayFullScreen,
              (v) => _set(context, (s) => s.airplayFullScreen = v),
            ),
            _toggle(
              'Main Screen Only',
              s.airplayTopScreenOnly,
              (v) => _set(context, (s) => s.airplayTopScreenOnly = v),
            ),
          ],
        ),
      ],
    );
  }
}

class CoresPage extends StatelessWidget {
  const CoresPage({super.key});

  static const order = [
    GameSystem.nes,
    GameSystem.genesis,
    GameSystem.snes,
    GameSystem.n64,
    GameSystem.gbc,
    GameSystem.gba,
    GameSystem.nds,
  ];

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Cores',
      children: [
        AdaptiveFormSection.insetGrouped(
          children: [
            for (final sys in order)
              AdaptiveListTile(
                title: Text(sys.fullName),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(sys.coreName, style: _dim),
                    const SizedBox(width: 6),
                    _chevron,
                  ],
                ),
                onTap: () => _push(context, CoreDetailPage(system: sys)),
              ),
          ],
        ),
      ],
    );
  }
}

class CoreDetailPage extends StatefulWidget {
  const CoreDetailPage({super.key, required this.system});
  final GameSystem system;

  @override
  State<CoreDetailPage> createState() => _CoreDetailPageState();
}

class _CoreDetailPageState extends State<CoreDetailPage> {
  File _file(BiosFile bios) =>
      File('${StoreScope.read(context).systemDir.path}/${bios.fileName}');

  Future<void> _import(BiosFile bios) async {
    final picked = await FilePicker.pickFiles();
    final path = picked.firstOrNull?.path;
    if (path == null || !mounted) return;
    final source = File(path);
    final size = await source.length();
    if (!bios.sizes.contains(size)) {
      if (!mounted) return;
      await inform(
        context,
        'Invalid ${bios.title}',
        'This file is ${_kb(size)}. A ${bios.title} dump is ${bios.sizes.map(_kb).join(' or ')}.',
      );
      return;
    }
    final target = _file(bios);
    await target.parent.create(recursive: true);
    await source.copy(target.path);
    if (mounted) setState(() {});
  }

  Future<void> _options(BiosFile bios) async {
    final added = _file(bios).existsSync();
    if (!added) return _import(bios);
    final choice = await showActionSheet(
      context,
      title: bios.title,
      message: bios.fileName,
      actions: const [
        SheetAction('replace', 'Replace'),
        SheetAction('remove', 'Remove', destructive: true),
      ],
    );
    if (choice == 'replace') return _import(bios);
    if (choice == 'remove') {
      await _file(bios).delete();
      if (mounted) setState(() {});
    }
  }

  static String _kb(int bytes) => '${(bytes / 1024).round()} KB';

  @override
  Widget build(BuildContext context) {
    final system = widget.system;
    AdaptiveListTile row(String k, String v, {VoidCallback? onTap}) =>
        AdaptiveListTile(
          title: Text(k),
          trailing: Text(
            v,
            style: onTap == null
                ? _dim
                : const TextStyle(color: OrbitColors.glow, fontSize: 16),
          ),
          onTap: onTap,
        );
    return _Page(
      title: system.coreName,
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('CORE'),
          children: [
            row('Name', system.coreName),
            row('Developer', system.coreDeveloper),
            row('Version', system.coreVersion),
            row('License', system.coreLicense),
            row(
              'Source',
              'GitHub',
              onTap: () => launchUrl(
                Uri.parse(system.coreSource),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('FAST FORWARD'),
          footer: const Text(
            'Used by every game on this system unless the game has its own speed.',
          ),
          children: [
            AdaptiveListTile(
              title: const Text('Speed'),
              trailing: ChoiceButton<double>(
                title: 'Fast Forward Speed',
                label:
                    '${(StoreScope.of(context).settings.systemFastForward[system.name] ?? 3).toStringAsFixed(0)}×',
                items: [
                  for (final sp in const [2.0, 3.0, 4.0, 8.0])
                    Choice(
                      '${sp.toStringAsFixed(0)}×',
                      sp,
                      selected:
                          (StoreScope.of(context)
                                  .settings
                                  .systemFastForward[system.name] ??
                              3) ==
                          sp,
                    ),
                ],
                onSelected: (v) =>
                    _set(context, (s) => s.systemFastForward[system.name] = v),
              ),
            ),
          ],
        ),
        if (system.biosFiles.isNotEmpty)
          AdaptiveFormSection.insetGrouped(
            header: const Text('BIOS'),
            footer: const Text(
              'Optional. Without them melonDS uses its built-in BIOS, which runs most games. '
              'Dump these files from your own Nintendo DS.',
            ),
            children: [
              for (final bios in system.biosFiles)
                AdaptiveListTile(
                  title: Text(bios.title),
                  subtitle: Text(bios.fileName),
                  trailing: _file(bios).existsSync()
                      ? _checkmark
                      : const Text(
                          'Import',
                          style: TextStyle(
                            color: OrbitColors.glow,
                            fontSize: 16,
                          ),
                        ),
                  onTap: () => _options(bios),
                ),
            ],
          ),
        if (system == GameSystem.gbc)
          AdaptiveFormSection.insetGrouped(
            header: const Text('GAME BOY'),
            footer: const Text(
              'Colours for original Game Boy games. Game Boy Color games keep their own.',
            ),
            children: [
              AdaptiveListTile(
                title: const Text('Color Palette'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Swatch(StoreScope.of(context).settings.gbPalette),
                    const SizedBox(width: 8),
                    _chevron,
                  ],
                ),
                onTap: () => _push(context, const GbPalettePage()),
                selected: _shown(context, GbPalettePage),
              ),
            ],
          ),
        if (system == GameSystem.n64)
          AdaptiveFormSection.insetGrouped(
            header: const Text('CUSTOMIZE MUPEN64PLUS'),
            footer: const Text(
              'Change the resolution or turn on texture packs in mupen64plus.cfg '
              '(On My iPhone › Retrova › system › Mupen64plus). Put texture packs in '
              'hires_texture (PNG) or cache (HTS/HTC). Changes apply the next time a game starts.',
            ),
            children: [
              AdaptiveListTile(
                title: const Text('Show in Files'),
                trailing: _chevron,
                onTap: () async {
                  final store = StoreScope.read(context);
                  await store.n64Config();
                  await launchUrl(
                    Uri.parse('shareddocuments://${store.n64Dir.path}'),
                    mode: LaunchMode.externalApplication,
                  );
                },
              ),
            ],
          ),
        if (system == GameSystem.nds)
          AdaptiveFormSection.insetGrouped(
            header: const Text('ONLINE'),
            footer: const Text(
              'Off until you choose a server. These servers are run by their own communities, '
              'not by Retrova or Nintendo. In a game, connect with its Nintendo WFC option.',
            ),
            children: [
              AdaptiveListTile(
                title: const Text('WFC Server'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      StoreScope.of(context).settings.wfcServer,
                      style: _dim,
                    ),
                    const SizedBox(width: 6),
                    _chevron,
                  ],
                ),
                onTap: () => _push(context, const OnlinePage()),
                selected: _shown(context, OnlinePage),
              ),
            ],
          ),
      ],
    );
  }
}

class OnlinePage extends StatelessWidget {
  const OnlinePage({super.key});

  static const servers = ['None', 'Wiimmfi', 'WiiLink WFC', 'AltWFC'];

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    final custom = !servers.contains(s.wfcServer);
    return _Page(
      title: 'WFC Server',
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('NINTENDO DS'),
          footer: const Text(
            'Everyone you play with must choose the same server. Changing servers may mean registering friend codes again. '
            'None uses your network\'s own DNS.',
          ),
          children: [
            for (final name in servers)
              _check(
                name,
                s.wfcServer == name,
                () => _set(context, (s) => s.wfcServer = name),
              ),
            _check(
              custom ? 'Custom: ${s.wfcServer}' : 'Custom…',
              custom,
              () async {
                final host = await promptText(
                  context,
                  'Custom Server',
                  hint: 'IP address or host name',
                  action: 'Use',
                );
                if (host != null && host.isNotEmpty && context.mounted) {
                  _set(context, (s) => s.wfcServer = host);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

class GbPalettePage extends StatelessWidget {
  const GbPalettePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Color Palette',
      children: [
        AdaptiveFormSection.insetGrouped(
          children: [
            for (final name in gbPalettes.keys)
              AdaptiveListTile(
                leading: _Swatch(name),
                title: Text(name),
                trailing: s.gbPalette == name ? _checkmark : null,
                onTap: () => _set(context, (s) => s.gbPalette = name),
              ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.palette);
  final String palette;

  @override
  Widget build(BuildContext context) {
    final colors = gbPalettes[palette] ?? gbPalettes.values.first;
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in colors) Container(width: 12, height: 22, color: c),
        ],
      ),
    );
  }
}

class AppIconPage extends StatelessWidget {
  const AppIconPage({super.key});

  static const icons = ['Retrova', 'Sunset', 'Mono', 'Midnight', 'Mint', 'Candy'];
  static const _channel = MethodChannel('orbit/icon');

  Future<void> _choose(BuildContext context, String name) async {
    final store = StoreScope.read(context);
    try {
      final ok = await _channel.invokeMethod<bool>(
        'set',
        name == icons.first ? null : name,
      );
      if (ok != true) return;
    } on MissingPluginException catch (_) {
    }
    store.settings.appIcon = name;
    await store.save();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'App Icon',
      children: [
        AdaptiveFormSection.insetGrouped(
          children: [
            for (final name in icons)
              AdaptiveListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/icons/$name.png',
                    width: 52,
                    height: 52,
                  ),
                ),
                title: Text(name),
                trailing: s.appIcon == name ? _checkmark : null,
                onTap: () => _choose(context, name),
              ),
          ],
        ),
      ],
    );
  }
}

class ExtrasPage extends StatelessWidget {
  const ExtrasPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Library & Menus',
      children: [
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Show the preview save state when you touch and hold a game.',
          ),
          children: [
            _toggle(
              'Game Previews',
              s.contextPreviews,
              (v) => _set(context, (s) => s.contextPreviews = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('LIBRARY PAGES'),
          footer: const Text(
            'Choose which extra pages appear before the console pages in your library.',
          ),
          children: [
            _toggle(
              'Favorites',
              s.showFavorites,
              (v) => _set(context, (s) => s.showFavorites = v),
            ),
            _toggle(
              'Recently Played',
              s.showRecent,
              (v) => _set(context, (s) => s.showRecent = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('PAUSE MENU'),
          footer: const Text(
            'Where the Library and Resume buttons sit in the pause menu.',
          ),
          children: [
            AdaptiveListTile(
              title: const Text('Button Placement'),
              trailing: ChoiceButton<PauseButtonPlacement>(
                title: 'Button Placement',
                label: s.pausePlacement == PauseButtonPlacement.top
                    ? 'Top'
                    : 'Bottom',
                items: [
                  for (final p in PauseButtonPlacement.values)
                    Choice(
                      p == PauseButtonPlacement.top ? 'Top' : 'Bottom',
                      p,
                      selected: s.pausePlacement == p,
                    ),
                ],
                onSelected: (value) =>
                    _set(context, (s) => s.pausePlacement = value),
              ),
            ),
          ],
        ),
        if (MediaQuery.sizeOf(context).shortestSide >= 600)
          AdaptiveFormSection.insetGrouped(
            footer: const Text(
              'Pause the game when you switch to another window with Stage '
              'Manager or Split View.',
            ),
            children: [
              _toggle(
                'Pause in Background Windows',
                s.pauseWhenInactive,
                (v) => _set(context, (s) => s.pauseWhenInactive = v),
              ),
            ],
          ),
      ],
    );
  }
}

class SyncPage extends StatelessWidget {
  const SyncPage({super.key});

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${t.day}/${t.month}/${t.year}';
  }

  static String serviceName(SyncService s) => switch (s) {
    SyncService.googleDrive => 'Google Drive',
    SyncService.dropbox => 'Dropbox',
    SyncService.folder => 'Files Folder',
  };

  /// Cloud services only show up in builds that have an app ID for them.
  static List<SyncService> services(SyncService current) => [
    for (final v in SyncService.values)
      if (v == current || (CloudAuth.of(v)?.configured ?? true)) v,
  ];

  static String summary(OrbitSettings s) {
    if (!s.syncEnabled) return 'Off';
    if (s.syncService != SyncService.folder) return serviceName(s.syncService);
    return switch (s.syncFolderName) {
      'com~apple~CloudDocs' => 'iCloud Drive',
      final n? => n,
      null => 'On',
    };
  }

  static Future<void> _use(
    BuildContext context,
    OrbitStore store,
    SyncService service,
  ) async {
    final sync = CloudSync.instance;
    final s = store.settings;
    if (service == SyncService.folder) {
      if (s.syncService != SyncService.folder) {
        await sync.signOut(store);
        s.syncService = SyncService.folder;
        await store.save();
      }
      if (s.syncBookmark == null && !await sync.chooseFolder(store)) return;
    } else {
      final auth = CloudAuth.of(service)!;
      if (!auth.configured) {
        if (context.mounted) {
          await inform(
            context,
            '${serviceName(service)} Unavailable',
            'Sync with a folder in Files instead.',
          );
        }
        return;
      }
      if (s.syncService == service && s.syncAccount != null) return;
      if (s.syncService != SyncService.folder) await sync.signOut(store);
      if (!await sync.signIn(store, service)) return;
    }
    await sync.syncNow(store);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.settings;
    final sync = CloudSync.instance;
    final cloud = s.syncService != SyncService.folder;
    final available = services(s.syncService);
    final cloudNames = [
      for (final v in available)
        if (v != SyncService.folder) '${serviceName(v)}, ',
    ].join().replaceFirst(RegExp(r', $'), ' or ');
    const dim = TextStyle(color: OrbitColors.textDim);
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) => _Page(
        title: 'Sync',
        children: [
          AdaptiveFormSection.insetGrouped(
            footer: Text(
              'Keep games, save files, save states and cheats in step across '
              'your devices, through ${cloudNames}a folder in '
              'Files (like iCloud Drive).',
            ),
            children: [
              _toggle(
                'Sync',
                s.syncEnabled,
                (v) async {
                  _set(context, (s) => s.syncEnabled = v);
                  if (v && !CloudSync.ready(s)) {
                    await _use(context, store, s.syncService);
                  }
                  await sync.syncIfEnabled(store);
                },
                symbol: 'icloud.fill',
                fallback: CupertinoIcons.cloud_fill,
              ),
            ],
          ),
          Reveal(
            visible: s.syncEnabled,
            child: AdaptiveFormSection.insetGrouped(
              footer: Text(
                sync.lastError ??
                    (sync.lastReport != null
                        ? 'Last sync: ${sync.lastReport}.'
                        : cloud
                        ? 'Retrova keeps everything in its own app folder, '
                              'apart from your other files.'
                        : 'Retrova keeps everything in a "Retrova Library" '
                              'folder inside the folder you choose.'),
              ),
              children: [
                if (available.length > 1)
                  AdaptiveListTile(
                    leading: const SettingsIcon(
                      'externaldrive.fill.badge.icloud',
                      CupertinoIcons.cloud,
                    ),
                    title: const Text('Service'),
                    trailing: ChoiceButton<SyncService>(
                      title: 'Sync With',
                      label: serviceName(s.syncService),
                      items: [
                        for (final v in available)
                          Choice(
                            serviceName(v),
                            v,
                            selected: s.syncService == v,
                          ),
                      ],
                      onSelected: (v) => _use(context, store, v),
                    ),
                  ),
                if (cloud)
                  AdaptiveListTile(
                    leading: const SettingsIcon(
                      'person.crop.circle.fill',
                      CupertinoIcons.person_crop_circle_fill,
                    ),
                    title: const Text('Account'),
                    trailing: Text(s.syncAccount ?? 'Sign In…', style: dim),
                    onTap: () async {
                      if (s.syncAccount == null) {
                        await _use(context, store, s.syncService);
                        return;
                      }
                      final out = await confirm(
                        context,
                        'Sign Out?',
                        'Retrova stops syncing with ${s.syncAccount}. Your '
                            'games stay on this device and in '
                            '${serviceName(s.syncService)}.',
                        action: 'Sign Out',
                        destructive: true,
                      );
                      if (out) await sync.signOut(store);
                    },
                  )
                else
                  AdaptiveListTile(
                    leading: const SettingsIcon(
                      'folder.fill',
                      CupertinoIcons.folder_fill,
                    ),
                    title: const Text('Folder'),
                    trailing: Text(switch (s.syncFolderName) {
                      null => 'Choose…',
                      'com~apple~CloudDocs' => 'iCloud Drive',
                      final n => n,
                    }, style: dim),
                    onTap: () async {
                      if (await sync.chooseFolder(store)) {
                        await sync.syncNow(store);
                      }
                    },
                  ),
                AdaptiveListTile(
                  leading: const SettingsIcon(
                    'arrow.triangle.2.circlepath',
                    CupertinoIcons.arrow_2_circlepath,
                  ),
                  title: const Text('Sync Now'),
                  trailing: sync.busy
                      ? const CupertinoActivityIndicator()
                      : Text(
                          s.lastSync == null ? 'Never' : _ago(s.lastSync!),
                          style: dim,
                        ),
                  onTap: !CloudSync.ready(s) || sync.busy
                      ? null
                      : () => sync.syncNow(store),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key});

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  final _user = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final user = _user.text.trim();
    if (user.isEmpty || _password.text.isEmpty) return;
    final error = await RetroAchievements.instance.signIn(user, _password.text);
    _password.clear();
    if (error != null && mounted) {
      await inform(context, 'Could Not Sign In', error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RetroAchievements.instance,
      builder: (context, _) {
        final ra = RetroAchievements.instance;
        return _Page(
          title: 'RetroAchievements',
          children: [
            AdaptiveFormSection.insetGrouped(
              children: const [
                AdaptiveListTile(
                  leading: SettingsIcon('rosette', CupertinoIcons.rosette),
                  title: Text(
                    'Earn achievements while you play your classic games.',
                  ),
                ),
              ],
            ),
            if (ra.signedIn) ...[
              AdaptiveFormSection.insetGrouped(
                header: const Text('ACCOUNT'),
                children: [
                  AdaptiveListTile(
                    title: const Text('Username'),
                    trailing: Text(ra.username ?? '', style: _dim),
                  ),
                  AdaptiveListTile(
                    title: const Text('Points'),
                    trailing: Text('${ra.score}', style: _dim),
                  ),
                ],
              ),
              AdaptiveFormSection.insetGrouped(
                footer: const Text(
                  'Earn achievements the hard way: loading save states and cheats are off '
                  'while playing. Turning it on restarts the current game. Games run in casual mode '
                  'until RetroAchievements approves Retrova for Hardcore.',
                ),
                children: [
                  _toggle('Hardcore Mode', ra.hardcore, (v) {
                    _set(context, (s) => s.achievementsHardcore = v);
                    ra.setHardcore(v);
                  }),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: AdaptiveButton(
                  onPressed: ra.signOut,
                  label: 'Sign Out',
                  style: AdaptiveButtonStyle.glass,
                ),
              ),
            ] else ...[
              AdaptiveFormSection.insetGrouped(
                header: const Text('ACCOUNT'),
                footer: const Text(
                  'Your password goes only to RetroAchievements.org; Retrova keeps just the sign-in token, in the Keychain.',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: CupertinoTextField(
                      controller: _user,
                      placeholder: 'Username',
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: CupertinoTextField(
                      controller: _password,
                      placeholder: 'Password',
                      obscureText: true,
                      onSubmitted: (_) => _signIn(),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: ra.busy
                    ? const CupertinoActivityIndicator()
                    : AdaptiveButton(
                        onPressed: _signIn,
                        label: 'Sign In',
                        style: AdaptiveButtonStyle.prominentGlass,
                        color: OrbitColors.glow,
                      ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class LabsPage extends StatelessWidget {
  const LabsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    AdaptiveFormSection section(String footer, Widget row) =>
        AdaptiveFormSection.insetGrouped(footer: Text(footer), children: [row]);
    AdaptiveListTile toggle(
      String title,
      bool value,
      void Function(OrbitSettings s, bool v) change,
    ) => _toggle(
      title,
      value,
      (v) => _set(context, (s) => change(s, v)),
      symbol: 'flask.fill',
      fallback: CupertinoIcons.lab_flask_solid,
    );
    return _Page(
      title: 'Labs',
      children: [
        section(
          'Recreate the look of old TVs and handheld screens, per system. '
          'Use the presets or import your own from the Files app.',
          _nav(
            context,
            'Custom Filters',
            'camera.filters',
            CupertinoIcons.color_filter,
            const FiltersPage(),
          ),
        ),
        section(
          'Keep the last 15 seconds of play, to save from the pause menu as '
          'a video with sound and your skin.',
          toggle(
            'Instant Replay',
            s.instantReplay,
            (s, v) => s.instantReplay = v,
          ),
        ),
        section(
          'Save screenshots into their own "Retrova" album in Photos.',
          toggle(
            'Screenshots Album',
            s.screenshotAlbum,
            (s, v) => s.screenshotAlbum = v,
          ),
        ),
        section(
          'Let other apps ask for your game list with '
          'retrova://gameInfo?scheme=<their scheme>. Retrova answers by opening '
          '<their scheme>://retrova?games=<base64url JSON>.',
          toggle(
            'Library Export',
            s.libraryExport,
            (s, v) => s.libraryExport = v,
          ),
        ),
        section(
          'Swap the two screens of DS games.',
          toggle(
            'Reverse DS Screens',
            s.reverseScreens,
            (s, v) => s.reverseScreens = v,
          ),
        ),
        section(
          'On an unfolded iPhone Duo, DS games show the top screen across '
          'the full width, with the touch screen and buttons below.',
          toggle(
            'Large DS Top Screen',
            s.dsLargeTop,
            (s, v) => s.dsLargeTop = v,
          ),
        ),
        section(
          'Keep the clock and battery visible while playing.',
          toggle(
            'Show Status Bar',
            s.statusBarInGame,
            (s, v) => s.statusBarInGame = v,
          ),
        ),
        section(
          'Draw finger positions. Useful for screen recordings and tutorials.',
          toggle('Show Touches', s.showTouches, (s, v) => s.showTouches = v),
        ),
        section(
          'Outline every button area of imported controller skins.',
          toggle(
            'Skin Debugging',
            s.skinDebugging,
            (s, v) => s.skinDebugging = v,
          ),
        ),
        section(
          'Show a short confirmation when you save, load or take a screenshot.',
          toggle(
            'Toast Notifications',
            s.toastNotifications,
            (s, v) => s.toastNotifications = v,
          ),
        ),
      ],
    );
  }
}

class AdvancedPage extends StatelessWidget {
  const AdvancedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = store.settings;
    return _Page(
      title: 'Advanced',
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('FAST FORWARD'),
          footer: const Text(
            "Caps fast forward at the highest speed each console's core supports.",
          ),
          children: [
            _toggle(
              'Speed Limit',
              s.fastForwardLimit,
              (v) => _set(context, (s) => s.fastForwardLimit = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Recently played games appear when you touch and hold the Retrova icon.',
          ),
          children: [
            _toggle(
              'Home Screen Shortcuts',
              s.recentShortcuts,
              (v) => _set(context, (s) => s.recentShortcuts = v),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          children: [
            AdaptiveListTile(
              leading: const SettingsIcon(
                'ladybug.fill',
                CupertinoIcons.ant_fill,
              ),
              title: const Text('Export Diagnostics Log'),
              onTap: () async {
                final f = File(
                  '${store.exportsDir.path}/retrova-log-${DateTime.now().millisecondsSinceEpoch}.txt',
                );
                await f.writeAsString(
                  store.errorLog.isEmpty
                      ? 'No errors recorded.'
                      : store.errorLog.join('\n'),
                );
                await SharePlus.instance.share(
                  ShareParams(files: [XFile(f.path)]),
                );
              },
            ),
            AdaptiveListTile(
              leading: const SettingsIcon(
                'trash.fill',
                CupertinoIcons.trash_fill,
                destructive: true,
              ),
              title: const Text(
                'Clear Auto Saves',
                style: TextStyle(color: CupertinoColors.systemRed),
              ),
              onTap: () async {
                final ok = await confirm(
                  context,
                  'Clear Auto Saves?',
                  'Manual, quick and locked states are kept.',
                  action: 'Clear',
                  destructive: true,
                );
                if (!ok) return;
                for (final st
                    in store.states
                        .where((x) => x.kind == StateKind.auto && !x.locked)
                        .toList()) {
                  await store.deleteState(st);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'About Retrova',
      children: [
        AdaptiveFormSection.insetGrouped(
          children: [
            AdaptiveListTile(
              title: const Text('Version'),
              trailing: const Text(orbitVersion, style: _dim),
            ),
            AdaptiveListTile(
              title: const Text('Engine'),
              trailing: const Text('Flutter', style: _dim),
            ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          children: [
            for (final (title, url) in const [
              ('Help & Support', 'https://mxtapp.website/retrova.html'),
              ('Privacy Policy', 'https://mxtapp.website/retrova-privacy.html'),
              ('Terms of Use', 'https://mxtapp.website/retrova-terms.html'),
              if (sourceCodeUrl != '') ('Source Code', sourceCodeUrl),
            ])
              AdaptiveListTile(
                title: Text(title),
                trailing: const OIcon(
                  'arrow.up.right.square',
                  fallback: CupertinoIcons.arrow_up_right_square,
                  size: 18,
                  color: CupertinoColors.systemGrey,
                ),
                onTap: () => launchUrl(
                  Uri.parse(url),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Retrova plays game files you own and does not download games. '
            'Signal, the one game included, was made for Retrova.\n\n'
            'Retrova is not affiliated with or endorsed by Nintendo, Sega or any other console maker. '
            'Console names belong to their owners and only show which game files work.',
          ),
          children: [
            AdaptiveListTile(
              title: const Text('Open-Source Licenses'),
              trailing: _chevron,
              onTap: () => _push(context, const LicensesPage()),
            ),
          ],
        ),
      ],
    );
  }
}

/// Flutter's own licence page needs Material localizations, which this app
/// does not load.
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  late final Future<Map<String, List<LicenseEntry>>> _licenses = _load();

  static Future<Map<String, List<LicenseEntry>>> _load() async {
    final all = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final name in entry.packages) {
        (all[name] ??= []).add(entry);
      }
    }
    return all;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _licenses,
      builder: (context, snapshot) {
        final all = snapshot.data;
        final cores = coreLicenses.values.toList();
        final others = [...?all?.keys.where((n) => !cores.contains(n))]
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
        return _Page(
          title: 'Licenses',
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(legalese, style: _dim),
            ),
            if (all == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: CupertinoActivityIndicator(),
              )
            else
              for (final (header, names) in [
                ('Emulator Cores', cores),
                ('Libraries', others),
              ])
                AdaptiveFormSection.insetGrouped(
                  header: Text(header),
                  children: [
                    for (final name in names)
                      AdaptiveListTile(
                        title: Text(name),
                        trailing: _chevron,
                        onTap: () => _push(
                          context,
                          _LicensePage(name, all[name] ?? const []),
                        ),
                      ),
                  ],
                ),
          ],
        );
      },
    );
  }
}

class _LicensePage extends StatelessWidget {
  const _LicensePage(this.name, this.entries);
  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: name,
      children: [
        for (final (i, entry) in entries.indexed) ...[
          if (i > 0) const SizedBox(height: 32),
          for (final p in entry.paragraphs)
            Padding(
              padding: EdgeInsets.fromLTRB(
                20 + 12.0 * (p.indent < 0 ? 0 : p.indent),
                0,
                20,
                10,
              ),
              child: Text(
                p.text,
                textAlign: p.indent == LicenseParagraph.centeredIndent
                    ? TextAlign.center
                    : null,
                style: const TextStyle(
                  fontSize: 13,
                  color: OrbitColors.textDim,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
