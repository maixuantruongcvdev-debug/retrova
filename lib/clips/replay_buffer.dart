import 'dart:typed_data';

import '../core/emulator_core.dart';
import '../models/models.dart';

class FrameInput {
  const FrameInput({
    this.buttons = 0,
    this.stickX = 0,
    this.stickY = 0,
    this.touchX = 0,
    this.touchY = 0,
    this.touching = false,
  });

  final int buttons;
  final double stickX, stickY, touchX, touchY;
  final bool touching;

  static int mask(Iterable<PadButton> pressed) {
    var m = 0;
    for (final b in pressed) {
      m |= 1 << b.index;
    }
    return m;
  }

  Set<PadButton> get pressed => {
    for (final b in PadButton.values)
      if (buttons & (1 << b.index) != 0) b,
  };

  bool sameAs(FrameInput o) =>
      buttons == o.buttons &&
      stickX == o.stickX &&
      stickY == o.stickY &&
      touchX == o.touchX &&
      touchY == o.touchY &&
      touching == o.touching;

  void applyTo(EmulatorCore core) {
    core
      ..setPressed(pressed)
      ..setStick(stickX, stickY)
      ..setTouch(touchX, touchY, down: touching);
  }
}

class ReplayBuffer {
  ReplayBuffer({this.keyEvery = 300, this.keep = 4});

  final int keyEvery;

  final int keep;

  final List<({int frame, Uint8List state})> _keys = [];
  final List<FrameInput> _inputs = [];

  int _start = 0;
  int _frame = 0;

  int get available => _keys.isEmpty ? 0 : _frame - _keys.first.frame;

  void record(EmulatorCore core, FrameInput input) {
    if (_frame % keyEvery == 0) {
      _keys.add((frame: _frame, state: core.saveState()));
      if (_keys.length > keep) {
        _keys.removeAt(0);
        final drop = _keys.first.frame - _start;
        _inputs.removeRange(0, drop);
        _start = _keys.first.frame;
      }
    }
    if (_keys.isEmpty) return;
    _inputs.add(input);
    _frame++;
  }

  void clear() {
    _keys.clear();
    _inputs.clear();
    _frame = 0;
    _start = 0;
  }

  ({Uint8List state, List<FrameInput> inputs, int skip})? plan(int frames) {
    if (_keys.isEmpty) return null;
    final from = _frame - frames;
    var key = _keys.first;
    for (final k in _keys) {
      if (k.frame <= from) key = k;
    }
    final inputs = _inputs.sublist(key.frame - _start);
    return (
      state: key.state,
      inputs: inputs,
      skip: (from - key.frame).clamp(0, inputs.length),
    );
  }
}
