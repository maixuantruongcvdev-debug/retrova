import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../core/emulator_core.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../library/game_tiles.dart' show QuickTap;
import '../widgets/orbit_kit.dart';
import '../widgets/motion.dart';

const cheatSymbols = [
  ('bolt.fill', CupertinoIcons.bolt_fill),
  ('heart.fill', CupertinoIcons.heart_fill),
  ('shield.fill', CupertinoIcons.shield_fill),
  ('star.fill', CupertinoIcons.star_fill),
  ('infinity', CupertinoIcons.infinite),
  ('dollarsign.circle.fill', CupertinoIcons.money_dollar_circle_fill),
  ('diamond.fill', CupertinoIcons.suit_diamond_fill),
  ('flame.fill', CupertinoIcons.flame_fill),
  ('timer', CupertinoIcons.timer),
  ('lock.open.fill', CupertinoIcons.lock_open_fill),
  ('eye.fill', CupertinoIcons.eye_fill),
  ('flask.fill', CupertinoIcons.lab_flask_solid),
  ('hare.fill', CupertinoIcons.hare_fill),
  ('key.fill', CupertinoIcons.lock_shield_fill),
  ('shippingbox.fill', CupertinoIcons.cube_box_fill),
  ('flag.fill', CupertinoIcons.flag_fill),
];

(String, IconData) cheatSymbol(int? index) =>
    cheatSymbols[(index ?? 0).clamp(0, cheatSymbols.length - 1)];

enum _CheatSort { name, added, modified }

class CheatsScreen extends StatefulWidget {
  const CheatsScreen({super.key, required this.game, required this.core});
  final Game game;
  final EmulatorCore core;

  @override
  State<CheatsScreen> createState() => _CheatsScreenState();
}

class _CheatsScreenState extends State<CheatsScreen> {
  _CheatSort _sort = _CheatSort.name;

  Future<void> _edit(Cheat? existing) async {
    await Navigator.of(context).push(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            CheatEditor(game: widget.game, core: widget.core, cheat: existing),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final list = store.cheatsFor(widget.game.id);
    switch (_sort) {
      case _CheatSort.name:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _CheatSort.added:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case _CheatSort.modified:
        list.sort(
          (a, b) => (b.modifiedAt ?? b.createdAt).compareTo(
            a.modifiedAt ?? a.createdAt,
          ),
        );
    }
    final native = PlatformInfo.isIOS26OrHigher();

    return AdaptiveScaffold(
      appBar: AdaptiveAppBar(
        title: 'Cheats',
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'arrow.up.arrow.down',
            icon: CupertinoIcons.arrow_up_arrow_down,
            label: 'Sort',
            menuItems: [
              AdaptivePopupMenuItem(
                label: 'Name',
                icon: 'textformat',
                selected: _sort == _CheatSort.name,
              ),
              AdaptivePopupMenuItem(
                label: 'Date Added',
                icon: 'calendar',
                selected: _sort == _CheatSort.added,
              ),
              AdaptivePopupMenuItem(
                label: 'Date Modified',
                icon: 'clock',
                selected: _sort == _CheatSort.modified,
              ),
            ],
            onMenuItemSelected: (i, _) =>
                setState(() => _sort = _CheatSort.values[i]),
          ),
        ],
      ),
      body: WithAction(
        action: OrbitAction(
          label: 'Add Code',
          icon: CupertinoIcons.add,
          onTap: () => _edit(null),
        ),
        child: list.isEmpty
            ? const KitEmpty(
                symbol: 'wand.and.stars',
                fallback: CupertinoIcons.wand_stars,
                title: 'No Cheats',
                message:
                    'Add a Game Genie, Action Replay or GameShark code '
                    'and switch it on while you play.',
              )
            : ListView(
                padding: EdgeInsets.only(
                  top: toolbarInset(context) + 4,
                  bottom: 120,
                ),
                children: [
                  _Summary(
                    on: list.where((c) => c.enabled).length,
                    total: list.length,
                  ),
                  for (final c in list)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: AdaptiveContextMenu(
                        actions: [
                          AdaptiveContextMenuAction(
                            title: 'Edit',
                            icon: native ? 'pencil' : CupertinoIcons.pencil,
                            onPressed: () => _edit(c),
                          ),
                          AdaptiveContextMenuAction(
                            title: 'Delete',
                            icon: native ? 'trash' : CupertinoIcons.trash,
                            isDestructive: true,
                            onPressed: () => store.deleteCheat(c),
                          ),
                        ],
                        child: _CheatCard(
                          cheat: c,
                          onTap: () {
                            c.enabled = !c.enabled;
                            store.upsertCheat(c);
                            setState(() {});
                          },
                        ),
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 6, 24, 0),
                    child: Text(
                      'Tap a cheat to switch it on or off. Touch and hold to edit.',
                      style: TextStyle(color: Kit.faint, fontSize: 13),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.on, required this.total});
  final int on;
  final int total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$on',
                style: const TextStyle(color: OrbitColors.glow),
              ),
              TextSpan(text: ' of $total on'),
            ],
          ),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: CupertinoColors.white,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Container(
            height: 6,
            color: const Color(0x1AFFFFFF),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: total == 0 ? 0 : on / total,
              heightFactor: 1,
              child: const ColoredBox(color: OrbitColors.glow),
            ),
          ),
        ),
      ],
    ),
  );
}

class _CheatCard extends StatelessWidget {
  const _CheatCard({required this.cheat, required this.onTap});
  final Cheat cheat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = cheat;
    final code = c.code.trim().split(RegExp(r'\s+')).take(2).join('  ');
    return Semantics(
      toggled: c.enabled,
      child: QuickTap(
        onTap: onTap,
        child: OrbitCard(
          highlight: c.enabled,
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            children: [
              KitGlyph(
                cheatSymbol(c.iconCodePoint).$1,
                cheatSymbol(c.iconCodePoint).$2,
                on: c.enabled,
                size: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${c.format}  ·  $code',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Kit.dim,
                        fontFamily: 'Menlo',
                      ),
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                child: CupertinoSwitch(
                  value: c.enabled,
                  activeTrackColor: OrbitColors.glow,
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CheatEditor extends StatefulWidget {
  const CheatEditor({
    super.key,
    required this.game,
    required this.core,
    this.cheat,
  });
  final Game game;
  final EmulatorCore core;
  final Cheat? cheat;

  @override
  State<CheatEditor> createState() => _CheatEditorState();
}

class _CheatEditorState extends State<CheatEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.cheat?.name ?? '',
  );
  late final TextEditingController _code = TextEditingController(
    text: widget.cheat?.code ?? '',
  );
  late String _format =
      widget.cheat?.format ?? widget.game.system.cheatFormats.first;
  late int _icon = widget.cheat?.iconCodePoint ?? 0;
  String? _error;

  String get _hint => switch (_format) {
    'Game Genie (6)' => 'XXXXXX',
    'Game Genie (8)' => 'XXXXXXXX',
    'Game Genie' => 'XXX-XXX-XXX',
    _ => 'XXXXXXXX YYYY',
  };

  Future<void> _save() async {
    final name = _name.text.trim();
    final code = _code.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _error = 'Give the cheat a name.');
      return;
    }
    if (!widget.core.validateCheat(code, _format)) {
      setState(() => _error = 'That isn’t a valid $_format code.');
      return;
    }
    final store = StoreScope.read(context);
    final c =
        widget.cheat ??
        Cheat(
          id: OrbitStore.newId(),
          gameId: widget.game.id,
          name: name,
          code: code,
          format: _format,
          createdAt: DateTime.now(),
        );
    c
      ..name = name
      ..code = code
      ..format = _format
      ..iconCodePoint = _icon;
    await store.upsertCheat(c);
    if (mounted) Navigator.pop(context);
  }

  Widget _field(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final formats = widget.game.system.cheatFormats;
    return AdaptiveScaffold(
      appBar: AdaptiveAppBar(
        title: widget.cheat == null ? 'New Cheat' : 'Edit Cheat',
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'checkmark',
            icon: CupertinoIcons.checkmark_alt,
            label: 'Save',
            prominent: true,
            tintColor: OrbitColors.glow,
            onPressed: _save,
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(top: toolbarInset(context) + 4, bottom: 60),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListenableBuilder(
              listenable: Listenable.merge([_name, _code]),
              builder: (context, _) => OrbitCard(
                highlight: true,
                radius: 24,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    KitGlyph(
                      cheatSymbols[_icon].$1,
                      cheatSymbols[_icon].$2,
                      on: true,
                      size: 48,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name.text.trim().isEmpty
                                ? 'New Cheat'
                                : _name.text.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: CupertinoColors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _code.text.trim().isEmpty
                                ? _format
                                : '$_format  ·  ${_code.text.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontFamily: 'Menlo',
                              color: Kit.dim,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const KitLabel('Name'),
          _field(
            AdaptiveTextField(
              controller: _name,
              placeholder: 'Infinite Lives',
              autofocus: widget.cheat == null,
            ),
          ),
          if (formats.length > 1) ...[
            const KitLabel('Code Type'),
            KitSegments(
              labels: formats,
              selected: formats.indexOf(_format),
              onChanged: (i) => setState(() => _format = formats[i]),
            ),
          ],
          KitLabel(
            'Code',
            trailing: Text(
              _hint,
              style: const TextStyle(
                fontSize: 13,
                fontFamily: 'Menlo',
                color: Kit.faint,
              ),
            ),
          ),
          _field(
            AdaptiveTextField(
              controller: _code,
              placeholder: _hint,
              minLines: 3,
              maxLines: 8,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(
                fontFamily: 'Menlo',
                letterSpacing: 1.5,
                color: CupertinoColors.white,
              ),
            ),
          ),
          Reveal(
            visible: _error != null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
              child: Text(
                _error ?? '',
                style: const TextStyle(color: OrbitColors.danger, fontSize: 13),
              ),
            ),
          ),
          const KitLabel('Icon'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < cheatSymbols.length; i++)
                  Semantics(
                    button: true,
                    selected: _icon == i,
                    child: GestureDetector(
                      onTap: () => setState(() => _icon = i),
                      child: KitGlyph(
                        cheatSymbols[i].$1,
                        cheatSymbols[i].$2,
                        on: _icon == i,
                        size: 46,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
