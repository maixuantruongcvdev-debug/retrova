import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../game/game_screen.dart';
import '../library/game_tiles.dart' show QuickTap;
import '../widgets/motion.dart';
import '../widgets/dialogs.dart';
import '../widgets/orbit_kit.dart';

enum StatesMode { save, load, browse }

class SaveStatesScreen extends StatefulWidget {
  const SaveStatesScreen({
    super.key,
    required this.game,
    required this.mode,
    this.host,
  });
  final Game game;
  final StatesMode mode;

  final GameScreenState? host;

  @override
  State<SaveStatesScreen> createState() => _SaveStatesScreenState();
}

class _SaveStatesScreenState extends State<SaveStatesScreen> {
  bool _sortByName = false;

  bool _selecting = false;
  final Set<String> _selected = {};

  Future<void> _deleteSelected(OrbitStore store) async {
    final picked = store.states.where((s) => _selected.contains(s.id)).toList();
    if (picked.isEmpty) return;
    final n = picked.length;
    final ok = await confirm(
      context,
      n == 1 ? 'Delete Save State?' : 'Delete $n Save States?',
      'This can’t be undone.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    for (final st in picked) {
      await store.deleteState(st);
    }
    if (mounted) {
      setState(() {
        _selected.clear();
        _selecting = false;
      });
    }
  }

  String _filter = 'All';

  static String _kind(SaveState s) => switch (s.kind) {
    StateKind.auto => 'Auto',
    StateKind.quick => 'Quick',
    StateKind.manual => 'Saved',
  };

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final all = store.statesFor(widget.game.id);
    if (_sortByName) {
      all.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo(
          (b.name ?? '').toLowerCase(),
        ),
      );
    } else {
      all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    final ok = all.where(store.isCompatible).toList();
    final filters = <String, List<SaveState>>{
      'All': ok,
      'Auto': ok.where((s) => s.kind == StateKind.auto).toList(),
      'Quick': ok.where((s) => s.kind == StateKind.quick).toList(),
      'Saved': ok.where((s) => s.kind == StateKind.manual).toList(),
      'Locked': ok.where((s) => s.locked).toList(),
      'Older': all.where((s) => !store.isCompatible(s)).toList(),
    }..removeWhere((k, v) => k != 'All' && v.isEmpty);
    if (!filters.containsKey(_filter)) _filter = 'All';
    final shown = filters[_filter] ?? const <SaveState>[];
    final hero = !_sortByName && !_selecting && shown.isNotEmpty
        ? shown.first
        : null;
    final rest = hero == null ? shown : shown.skip(1).toList();

    final title = switch (widget.mode) {
      StatesMode.save => 'Save State',
      StatesMode.load => 'Load State',
      StatesMode.browse => 'Save States',
    };
    final saving = widget.mode == StatesMode.save && widget.host != null;

    final body = all.isEmpty
        ? KitEmpty(
            symbol: 'square.stack.3d.up.slash',
            fallback: CupertinoIcons.square_stack_3d_up_slash,
            title: 'No Save States',
            message: saving
                ? 'Save this moment to come back to it any time.'
                : 'Save while playing to see states here.',
          )
        : ListView(
            padding: EdgeInsets.only(
              top: toolbarInset(context) + 4,
              bottom: saving ? 120 : 60,
            ),
            children: [
              if (filters.length > 1)
                KitSegments(
                  labels: filters.keys.toList(),
                  selected: filters.keys.toList().indexOf(_filter),
                  onChanged: (i) =>
                      setState(() => _filter = filters.keys.elementAt(i)),
                ),
              AnimatedSwitcher(
                duration: Motion.normal,
                reverseDuration: Motion.fast,
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.curveIn,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: Column(
                  key: ValueKey('$_filter|$_sortByName|$_selecting'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hero != null) ...[
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _wrap(store, hero, _heroCard(store, hero)),
                      ),
                    ],
                    ..._timeline(store, rest),
                  ],
                ),
              ),
            ],
          );

    return AdaptiveScaffold(
      appBar: AdaptiveAppBar(
        title: title,
        actions: [
          if (_selecting) ...[
            AdaptiveAppBarAction(
              iosSymbol: 'trash',
              icon: CupertinoIcons.trash,
              label: 'Delete',
              tintColor: OrbitColors.danger,
              onPressed: () => _deleteSelected(store),
            ),
            AdaptiveAppBarAction(
              iosSymbol: 'checkmark',
              icon: CupertinoIcons.checkmark_alt,
              label: 'Done',
              prominent: true,
              tintColor: OrbitColors.glow,
              onPressed: () => setState(() {
                _selecting = false;
                _selected.clear();
              }),
            ),
          ] else ...[
            if (all.isNotEmpty)
              AdaptiveAppBarAction(
                iosSymbol: 'checkmark.circle',
                icon: CupertinoIcons.checkmark_circle,
                label: 'Select',
                onPressed: () => setState(() => _selecting = true),
              ),
            AdaptiveAppBarAction(
              iosSymbol: 'arrow.up.arrow.down',
              icon: CupertinoIcons.arrow_up_arrow_down,
              label: 'Sort',
              menuItems: [
                AdaptivePopupMenuItem(
                  label: 'Newest First',
                  icon: 'calendar',
                  selected: !_sortByName,
                ),
                AdaptivePopupMenuItem(
                  label: 'Name',
                  icon: 'textformat',
                  selected: _sortByName,
                ),
              ],
              onMenuItemSelected: (i, _) =>
                  setState(() => _sortByName = i == 1),
            ),
          ],
        ],
      ),
      body: WithAction(
        action: saving && !_selecting
            ? OrbitAction(
                label: 'Save This Moment',
                icon: CupertinoIcons.add,
                onTap: () async {
                  final host = widget.host;
                  if (host == null) return;
                  await host.saveState(StateKind.manual);
                  host.showToast('State Saved');
                  if (mounted) setState(() {});
                },
              )
            : null,
        child: body,
      ),
    );
  }

  List<Widget> _timeline(OrbitStore store, List<SaveState> states) {
    final out = <Widget>[];
    String? day;
    for (final s in states) {
      final d = _sortByName ? 'All States' : Kit.day(s.createdAt);
      if (d != day) {
        day = d;
        out.add(KitLabel(d));
      }
      out.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: _wrap(store, s, _row(store, s)),
        ),
      );
    }
    return out;
  }

  Widget _thumb(OrbitStore store, SaveState s) {
    final f = store.stateThumb(s);
    return Image.file(
      f,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
      cacheWidth: 480,
      errorBuilder: (_, _, _) => const ColoredBox(color: Kit.cardHi),
    );
  }

  Widget _wrap(OrbitStore store, SaveState s, Widget card) {
    if (_selecting) {
      final on = _selected.contains(s.id);
      return GestureDetector(
        onTap: () =>
            setState(() => on ? _selected.remove(s.id) : _selected.add(s.id)),
        child: Stack(
          children: [
            Opacity(opacity: on ? 1 : 0.55, child: card),
            Positioned(
              right: 14,
              top: 0,
              bottom: 0,
              child: Center(
                child: Icon(
                  on
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  color: on ? OrbitColors.glow : CupertinoColors.white,
                  size: 26,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return AdaptiveContextMenu(
      previewBuilder: (_) => SizedBox(
        width: 300,
        child: AspectRatio(
          aspectRatio: widget.game.system.screenSize.aspectRatio,
          child: _thumb(store, s),
        ),
      ),
      actions: _actions(store, s),
      child: QuickTap(onTap: () => _onTap(store, s), child: card),
    );
  }

  String get _verb => widget.mode == StatesMode.save ? 'Overwrite' : 'Load';

  Widget _badges(SaveState s) {
    final preview = widget.game.previewStateId == s.id;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (s.locked)
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Icon(CupertinoIcons.lock_fill, size: 13, color: Kit.dim),
          ),
        if (preview)
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Icon(CupertinoIcons.eye_fill, size: 13, color: Kit.dim),
          ),
      ],
    );
  }

  Widget _heroCard(OrbitStore store, SaveState s) {
    final aspect = widget.game.system.screenSize.aspectRatio;
    return OrbitCard(
      padding: const EdgeInsets.all(10),
      radius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: aspect.clamp(1.5, 1.8),
              child: ColoredBox(
                color: CupertinoColors.black,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: aspect,
                    child: _thumb(store, s),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LATEST · ${_kind(s).toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: OrbitColors.glow,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              s.name ?? Kit.ago(s.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: CupertinoColors.white,
                              ),
                            ),
                          ),
                          _badges(s),
                        ],
                      ),
                    ],
                  ),
                ),
                if (widget.host != null)
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: OrbitColors.glow,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      _verb,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.white,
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

  Widget _row(OrbitStore store, SaveState s) {
    final aspect = widget.game.system.screenSize.aspectRatio;
    return OrbitCard(
      padding: const EdgeInsets.all(8),
      radius: 20,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: SizedBox(
              width: 104,
              height: 104 / aspect.clamp(1.0, 1.8),
              child: _thumb(store, s),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        s.name ?? '${_kind(s)} State',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ),
                    _badges(s),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${_kind(s)} · ${Kit.clock(s.createdAt)} · '
                  '${Kit.ago(s.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Kit.dim),
                ),
              ],
            ),
          ),
          if (!_selecting && widget.host != null)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: Kit.faint,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _onTap(OrbitStore store, SaveState s) async {
    final host = widget.host;
    if (host == null) return;
    if (widget.mode == StatesMode.save) {
      if (s.locked) {
        host.showToast('Locked states can’t be overwritten');
        return;
      }
      final ok = await confirm(
        context,
        'Overwrite Save State?',
        'This replaces it with the current moment.',
        action: 'Overwrite',
      );
      if (ok) {
        await store.replaceStateData(s, host.core.saveState());
        host.showToast('State Overwritten');
      }
    } else {
      if (!store.isCompatible(s)) {
        final go = await confirm(
          context,
          'Incompatible Save State',
          'This state was made with ${s.core ?? 'an earlier core'} '
              '${s.coreVersion}. Retrova now uses '
              '${widget.game.system.coreName} '
              '${widget.game.system.coreVersion}, so it may not load '
              'correctly.',
          action: 'Load Anyway',
        );
        if (!go || !mounted) return;
      }
      await host.loadState(s);
      if (mounted) Navigator.pop(context);
    }
  }

  List<AdaptiveContextMenuAction> _actions(OrbitStore store, SaveState s) {
    final native = PlatformInfo.isIOS26OrHigher();
    dynamic icon(String symbol, IconData fallback) =>
        native ? symbol : fallback;
    return [
      AdaptiveContextMenuAction(
        title: 'Use as Game Preview',
        icon: icon('eye', CupertinoIcons.eye),
        onPressed: () async {
          widget.game.previewStateId = s.id;
          await store.save();
        },
      ),
      AdaptiveContextMenuAction(
        title: 'Rename',
        icon: icon('pencil', CupertinoIcons.pencil),
        onPressed: () async {
          final name = await promptText(
            context,
            'Rename Save State',
            initial: s.name ?? '',
          );
          if (name != null) {
            s.name = name.trim().isEmpty ? null : name.trim();
            await store.save();
          }
        },
      ),
      AdaptiveContextMenuAction(
        title: s.locked ? 'Unlock' : 'Lock',
        icon: icon(
          s.locked ? 'lock.open' : 'lock',
          s.locked ? CupertinoIcons.lock_open : CupertinoIcons.lock,
        ),
        onPressed: () async {
          s.locked = !s.locked;
          await store.save();
        },
      ),
      AdaptiveContextMenuAction(
        title: 'Replace from File',
        icon: icon('doc.badge.arrow.up', CupertinoIcons.doc),
        onPressed: () async {
          final picked = await FilePicker.pickFiles();
          final path = picked.firstOrNull?.path;
          if (path != null) {
            await store.replaceStateData(s, await File(path).readAsBytes());
          }
        },
      ),
      AdaptiveContextMenuAction(
        title: 'Export',
        icon: icon('square.and.arrow.up', CupertinoIcons.share),
        onPressed: () async {
          final f = await store.exportState(s);
          await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
        },
      ),
      AdaptiveContextMenuAction(
        title: 'Export for Other Emulators',
        icon: icon('square.and.arrow.up.on.square', CupertinoIcons.share_up),
        onPressed: () async {
          final f = await store.exportStateForEmulators(s);
          await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
        },
      ),
      AdaptiveContextMenuAction(
        title: 'Delete',
        icon: icon('trash', CupertinoIcons.trash),
        isDestructive: true,
        onPressed: () async {
          final ok = await confirm(
            context,
            'Delete Save State?',
            'This can’t be undone.',
            action: 'Delete',
            destructive: true,
          );
          if (ok) await store.deleteState(s);
        },
      ),
    ];
  }
}
