part of 'settings_screen.dart';

class CustomizeControlsPage extends StatelessWidget {
  const CustomizeControlsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Customize Controls',
      children: [
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Change which controller buttons and keyboard keys press each button, '
            'or map them to Retrova actions such as Fast Forward and Quick Save.',
          ),
          children: [
            for (final system in GameSystem.values)
              _nav(
                context,
                system.fullName,
                'gamecontroller.fill',
                CupertinoIcons.game_controller_solid,
                ControlMappingPage(system: system),
                value:
                    s.inputMaps.containsKey('pad.${system.name}') ||
                        s.inputMaps.containsKey('key.${system.name}')
                    ? 'Custom'
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

class ControlMappingPage extends StatefulWidget {
  const ControlMappingPage({super.key, required this.system});
  final GameSystem system;

  @override
  State<ControlMappingPage> createState() => _ControlMappingPageState();
}

class _ControlMappingPageState extends State<ControlMappingPage> {
  String _kind = 'pad';

  GameSystem get system => widget.system;
  String get _key => '$_kind.${system.name}';

  Map<String, String> _map(OrbitSettings s) =>
      s.inputMaps[_key] ??
      (_kind == 'pad' ? defaultPadMap(system) : defaultKeyMap(system));

  String _inputLabel(String id) =>
      _kind == 'pad' ? padInputLabel(id) : keyInputLabel(id);

  Future<void> _assign(String target) async {
    final store = StoreScope.read(context);
    final result = await showCupertinoDialog<String>(
      context: context,
      builder: (_) => _ListenDialog(
        keyboard: _kind == 'key',
        target: targetLabel(system, target),
      ),
    );
    if (result == null || !mounted) return;
    final map = Map<String, String>.of(_map(store.settings));
    if (result == _ListenDialog.clear) {
      map.removeWhere((_, t) => t == target);
    } else {
      map[result] = target;
    }
    store.settings.inputMaps[_key] = map;
    await store.save();
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    final store = StoreScope.read(context);
    store.settings.inputMaps.remove(_key);
    await store.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    final map = _map(s);
    final custom = s.inputMaps.containsKey(_key);
    return _Page(
      title: system.shortName,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: CupertinoSlidingSegmentedControl<String>(
            groupValue: _kind,
            children: const {
              'pad': Text('Game Controller'),
              'key': Text('Keyboard'),
            },
            onValueChanged: (v) {
              if (v != null) setState(() => _kind = v);
            },
          ),
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('BUTTONS'),
          footer: const Text(
            'Tap a button, then press the input you want for it.',
          ),
          children: [
            for (final t in mappableTargets(system))
              if (!inputActions.contains(t)) _row(map, t),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('ACTIONS'),
          footer: Text(
            _kind == 'pad'
                ? 'The Home button always opens the menu.'
                : 'Escape opens the menu unless you map it to something else.',
          ),
          children: [for (final t in inputActions) _row(map, t)],
        ),
        if (custom)
          AdaptiveFormSection.insetGrouped(
            children: [
              AdaptiveListTile(
                title: const Text(
                  'Reset to Defaults',
                  style: TextStyle(color: OrbitColors.danger),
                ),
                onTap: _reset,
              ),
            ],
          ),
      ],
    );
  }

  AdaptiveListTile _row(Map<String, String> map, String target) {
    final inputs = [
      for (final e in map.entries)
        if (e.value == target) _inputLabel(e.key),
    ];
    return AdaptiveListTile(
      title: Text(targetLabel(system, target)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Text(
              inputs.isEmpty ? 'None' : inputs.join(', '),
              style: _dim,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          _chevron,
        ],
      ),
      onTap: () => _assign(target),
    );
  }
}

class _ListenDialog extends StatefulWidget {
  const _ListenDialog({required this.keyboard, required this.target});
  final bool keyboard;
  final String target;

  static const clear = '\u0000clear';

  @override
  State<_ListenDialog> createState() => _ListenDialogState();
}

class _ListenDialogState extends State<_ListenDialog> {
  Timer? _poll;
  final _held = <String>{};
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (widget.keyboard) {
      HardwareKeyboard.instance.addHandler(_onKey);
    } else {
      for (var i = 0; i < GamePads.count; i++) {
        _held.addAll(pressedPadInputs(GamePads.read(i)));
      }
      _poll = Timer.periodic(const Duration(milliseconds: 16), (_) => _scan());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _finish(String id) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(id);
  }

  void _scan() {
    final now = <String>{};
    for (var i = 0; i < GamePads.count; i++) {
      now.addAll(pressedPadInputs(GamePads.read(i)));
    }
    final fresh = now.difference(_held);
    _held
      ..removeWhere((id) => !now.contains(id))
      ..addAll(now);
    if (fresh.isNotEmpty) _finish(fresh.first);
  }

  bool _onKey(KeyEvent e) {
    if (e is KeyDownEvent) _finish('${e.logicalKey.keyId}');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(widget.target),
      content: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          widget.keyboard
              ? 'Press a key on your keyboard.'
              : GamePads.count == 0
              ? 'Connect a game controller, then press one of its buttons.'
              : 'Press a button on your controller.',
        ),
      ),
      actions: [
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => _finish(_ListenDialog.clear),
          child: const Text('Clear'),
        ),
        CupertinoDialogAction(
          onPressed: () {
            _done = true;
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
