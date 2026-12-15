import 'package:flutter/services.dart';
import 'package:orbit_cores/orbit_cores.dart';

import '../models/models.dart';

class ExternalInput {
  const ExternalInput(
    this.buttons, {
    this.stickX = 0,
    this.stickY = 0,
    this.menu = false,
    this.actions = const {},
  });
  static const none = ExternalInput({});

  final Set<PadButton> buttons;

  final double stickX, stickY;

  final bool menu;

  final Set<String> actions;
}

const _deadZone = 0.2;
const _digital = 0.5;

const inputActions = [
  'menu',
  'fastForward',
  'toggleFastForward',
  'quickSave',
  'quickLoad',
  'screenshot',
  'split',
];

String actionLabel(String action) => switch (action) {
  'menu' => 'Menu',
  'fastForward' => 'Fast Forward (Hold)',
  'toggleFastForward' => 'Fast Forward (Toggle)',
  'quickSave' => 'Quick Save',
  'quickLoad' => 'Quick Load',
  'screenshot' => 'Screenshot',
  'split' => 'Speedrun Split',
  _ => action,
};

const padInputs = [
  'up',
  'down',
  'left',
  'right',
  'south',
  'east',
  'west',
  'north',
  'l1',
  'r1',
  'l2',
  'r2',
  'l3',
  'r3',
  'start',
  'select',
  'rsUp',
  'rsDown',
  'rsLeft',
  'rsRight',
];

String padInputLabel(String id) => switch (id) {
  'up' => 'D-Pad Up',
  'down' => 'D-Pad Down',
  'left' => 'D-Pad Left',
  'right' => 'D-Pad Right',
  'south' => 'A',
  'east' => 'B',
  'west' => 'X',
  'north' => 'Y',
  'l1' => 'L1',
  'r1' => 'R1',
  'l2' => 'L2',
  'r2' => 'R2',
  'l3' => 'L3',
  'r3' => 'R3',
  'start' => 'Menu',
  'select' => 'Options',
  'rsUp' => 'Right Stick Up',
  'rsDown' => 'Right Stick Down',
  'rsLeft' => 'Right Stick Left',
  'rsRight' => 'Right Stick Right',
  _ => id,
};

List<String> mappableTargets(GameSystem system) => [
  'up',
  'down',
  'left',
  'right',
  for (final b in system.faceButtons) b.name,
  if (system == GameSystem.genesis) ...['x', 'y', 'z'],
  if (system.hasShoulders) ...['l', 'r'],
  if (system == GameSystem.n64) ...['cUp', 'cDown', 'cLeft', 'cRight'],
  'start',
  'select',
  ...inputActions,
];

String targetLabel(GameSystem system, String target) {
  if (inputActions.contains(target)) return actionLabel(target);
  final b = PadButton.values.asNameMap()[target];
  if (b == null) return target;
  return switch (b) {
    PadButton.up => 'Up',
    PadButton.down => 'Down',
    PadButton.left => 'Left',
    PadButton.right => 'Right',
    PadButton.start => 'Start',
    PadButton.select => 'Select',
    PadButton.cUp => 'C Up',
    PadButton.cDown => 'C Down',
    PadButton.cLeft => 'C Left',
    PadButton.cRight => 'C Right',
    _ => b.name.toUpperCase(),
  };
}

Map<String, String> defaultPadMap(GameSystem system) => {
  'up': 'up',
  'down': 'down',
  'left': 'left',
  'right': 'right',
  'start': 'start',
  'select': 'select',
  ...switch (system) {
    GameSystem.nes ||
    GameSystem.gbc ||
    GameSystem.gba => {'east': 'a', 'south': 'b', 'north': 'a', 'west': 'b'},
    GameSystem.snes ||
    GameSystem.nds => {'east': 'a', 'south': 'b', 'north': 'x', 'west': 'y'},
    GameSystem.genesis => {
      'west': 'a',
      'south': 'b',
      'east': 'c',
      'l1': 'x',
      'north': 'y',
      'r1': 'z',
    },
    GameSystem.n64 => {
      'south': 'a',
      'west': 'b',
      'l2': 'z',
      'r2': 'z',
      'north': 'cUp',
      'east': 'cRight',
      'rsUp': 'cUp',
      'rsDown': 'cDown',
      'rsLeft': 'cLeft',
      'rsRight': 'cRight',
    },
  },
  if (system.hasShoulders) ...{
    'l1': 'l',
    'r1': 'r',
    if (system != GameSystem.n64) ...{'l2': 'l', 'r2': 'r'},
  },
};

Map<String, String> defaultKeyMap(GameSystem system) {
  String k(LogicalKeyboardKey key) => '${key.keyId}';
  final genesis = system == GameSystem.genesis;
  return {
    k(LogicalKeyboardKey.arrowUp): 'up',
    k(LogicalKeyboardKey.arrowDown): 'down',
    k(LogicalKeyboardKey.arrowLeft): 'left',
    k(LogicalKeyboardKey.arrowRight): 'right',
    k(LogicalKeyboardKey.enter): 'start',
    k(LogicalKeyboardKey.space): 'select',
    k(LogicalKeyboardKey.keyX): 'a',
    k(LogicalKeyboardKey.keyZ): 'b',
    k(LogicalKeyboardKey.keyS): genesis ? 'c' : 'x',
    k(LogicalKeyboardKey.keyA): 'y',
    k(LogicalKeyboardKey.keyQ): genesis ? 'x' : 'l',
    k(LogicalKeyboardKey.keyW): genesis ? 'z' : 'r',
    k(LogicalKeyboardKey.escape): 'menu',
    if (system == GameSystem.n64) ...{
      k(LogicalKeyboardKey.keyE): 'z',
      k(LogicalKeyboardKey.keyI): 'cUp',
      k(LogicalKeyboardKey.keyK): 'cDown',
      k(LogicalKeyboardKey.keyJ): 'cLeft',
      k(LogicalKeyboardKey.keyL): 'cRight',
    },
  };
}

String keyInputLabel(String id) {
  final key = LogicalKeyboardKey.findKeyByKeyId(int.tryParse(id) ?? -1);
  final label = key?.keyLabel ?? '';
  return label.trim().isEmpty ? (key?.debugName ?? id) : label.toUpperCase();
}

Map<int, int> assignPads(Map<int, String> chosen, List<String> connected) {
  final out = <int, int>{};
  final taken = <int>{};
  for (var p = 1; p <= 4; p++) {
    final i = connected.indexOf(chosen[p] ?? '');
    if (i >= 0 && !taken.contains(i)) {
      out[p - 1] = i;
      taken.add(i);
    }
  }
  if (!out.containsKey(0)) {
    for (var i = 0; i < connected.length; i++) {
      if (!taken.contains(i)) {
        out[0] = i;
        break;
      }
    }
  }
  return out;
}

ExternalInput readExternalInput(
  GameSystem system, {
  int? pad = 0,
  Map<String, String>? padMap,
  Map<String, String>? keyMap,
}) => _read(
  system,
  pad == null ? GamePadState.none : GamePads.read(pad),
  padMap: padMap,
  keyMap: keyMap,
  keyboard: true,
);

ExternalInput readPlayerInput(
  GameSystem system,
  int pad, {
  Map<String, String>? padMap,
}) => _read(system, GamePads.read(pad), padMap: padMap, keyboard: false);

ExternalInput _read(
  GameSystem system,
  GamePadState pad, {
  required bool keyboard,
  Map<String, String>? padMap,
  Map<String, String>? keyMap,
}) {
  final keys = keyboard
      ? HardwareKeyboard.instance.logicalKeysPressed
      : const <LogicalKeyboardKey>{};
  final targets = {
    ...mapTargets(pressedPadInputs(pad), padMap ?? defaultPadMap(system)),
    ...mapTargets({
      for (final k in keys) '${k.keyId}',
    }, keyMap ?? defaultKeyMap(system)),
  };
  final buttons = _buttons(targets);
  if (system != GameSystem.n64) {
    if (pad.leftY < -_digital) buttons.add(PadButton.up);
    if (pad.leftY > _digital) buttons.add(PadButton.down);
    if (pad.leftX < -_digital) buttons.add(PadButton.left);
    if (pad.leftX > _digital) buttons.add(PadButton.right);
  }
  final hasStick = system.hasStick;
  double dz(double v) => v.abs() < _deadZone ? 0 : v;
  return ExternalInput(
    buttons,
    stickX: hasStick ? dz(pad.leftX) : 0,
    stickY: hasStick ? dz(pad.leftY) : 0,
    menu: pad[GamePadState.home] || targets.contains('menu'),
    actions: {
      for (final t in targets)
        if (inputActions.contains(t) && t != 'menu') t,
    },
  );
}

const _bits = {
  'south': GamePadState.south,
  'east': GamePadState.east,
  'west': GamePadState.west,
  'north': GamePadState.north,
  'l1': GamePadState.l1,
  'r1': GamePadState.r1,
  'l2': GamePadState.l2,
  'r2': GamePadState.r2,
  'l3': GamePadState.l3,
  'r3': GamePadState.r3,
  'start': GamePadState.start,
  'select': GamePadState.select,
  'up': GamePadState.up,
  'down': GamePadState.down,
  'left': GamePadState.left,
  'right': GamePadState.right,
};

Set<String> pressedPadInputs(GamePadState p) => {
  for (final MapEntry(:key, :value) in _bits.entries)
    if (p[value]) key,
  if (p.rightY < -_digital) 'rsUp',
  if (p.rightY > _digital) 'rsDown',
  if (p.rightX < -_digital) 'rsLeft',
  if (p.rightX > _digital) 'rsRight',
};

Set<String> mapTargets(Set<String> pressed, Map<String, String> map) => {
  for (final i in pressed) ?map[i],
};

Set<PadButton> _buttons(Set<String> targets) {
  final byName = PadButton.values.asNameMap();
  return {for (final t in targets) ?byName[t]};
}

Set<PadButton> padButtons(GameSystem system, GamePadState p) {
  final out = _buttons(mapTargets(pressedPadInputs(p), defaultPadMap(system)));
  if (system != GameSystem.n64) {
    if (p.leftY < -_digital) out.add(PadButton.up);
    if (p.leftY > _digital) out.add(PadButton.down);
    if (p.leftX < -_digital) out.add(PadButton.left);
    if (p.leftX > _digital) out.add(PadButton.right);
  }
  return out;
}

Set<PadButton> keyButtons(GameSystem system, Set<LogicalKeyboardKey> keys) =>
    _buttons(
      mapTargets({for (final k in keys) '${k.keyId}'}, defaultKeyMap(system)),
    );
