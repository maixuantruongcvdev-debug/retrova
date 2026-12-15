import 'dart:io';
import 'dart:typed_data';

import 'package:orbit_cores/orbit_cores.dart';

import '../models/models.dart';
import 'emulator_core.dart';

RetroCore? retroCoreFor(GameSystem system) => switch (system) {
  GameSystem.gbc || GameSystem.gba => RetroCore.mgbaCore,
  GameSystem.nes => RetroCore.nestopiaCore,
  GameSystem.genesis => RetroCore.clownmdemuCore,
  GameSystem.snes => RetroCore.bsnesCore,
  GameSystem.nds => RetroCore.melondsCore,
  GameSystem.n64 when Platform.isIOS => RetroCore.mupen64plusCore,
  _ => null,
};

class RetroEmulatorCore extends EmulatorCore {
  RetroEmulatorCore._(this.system, this._core);

  static RetroEmulatorCore? tryLoad(
    GameSystem system,
    Uint8List rom, {
    String? path,
    String? systemDirectory,
    Map<String, String> options = const {},
    (Uint8List, String)? slot2,
  }) {
    final core = retroCoreFor(system);
    if (core == null) return null;
    if (core.isLoaded) core.unload();
    if (systemDirectory != null) core.setSystemDirectory(systemDirectory);
    if (!core.load(rom, path: path, options: options, slot2: slot2)) {
      return null;
    }
    return RetroEmulatorCore._(system, core);
  }

  final RetroCore _core;
  Uint8List _frame = Uint8List(0);

  @override
  bool get onlineSession => _core.wfcOnline;

  @override
  void reset() => _core.reset();

  @override
  final GameSystem system;
  @override
  int get width => _core.width;
  @override
  int get height => _core.height;
  @override
  double get fps => _core.fps;

  @override
  Uint8List get frameBuffer => _frame;

  @override
  void load(Uint8List rom) {}

  @override
  void setPressed(Set<PadButton> buttons) => setPlayerPressed(0, buttons);

  @override
  void setPlayerPressed(int port, Set<PadButton> buttons) {
    var mask = 0;
    final genesis = system == GameSystem.genesis;
    final n64 = system == GameSystem.n64;
    if (n64) {
      double axis(PadButton neg, PadButton pos) =>
          (buttons.contains(pos) ? 1.0 : 0.0) -
          (buttons.contains(neg) ? 1.0 : 0.0);
      _core.setPortAnalog(
        port,
        1,
        axis(PadButton.cLeft, PadButton.cRight),
        axis(PadButton.cUp, PadButton.cDown),
      );
    }
    for (final b in buttons) {
      mask |= switch (b) {
        PadButton.a when n64 => RetroPad.b,
        PadButton.b when n64 => RetroPad.y,
        PadButton.z when n64 => RetroPad.l2,
        PadButton.a when genesis => RetroPad.y,
        PadButton.c when genesis => RetroPad.a,
        PadButton.x when genesis => RetroPad.l,
        PadButton.y when genesis => RetroPad.x,
        PadButton.z when genesis => RetroPad.r,
        PadButton.x => RetroPad.x,
        PadButton.y => RetroPad.y,
        PadButton.up => RetroPad.up,
        PadButton.down => RetroPad.down,
        PadButton.left => RetroPad.left,
        PadButton.right => RetroPad.right,
        PadButton.a => RetroPad.a,
        PadButton.b => RetroPad.b,
        PadButton.l => RetroPad.l,
        PadButton.r => RetroPad.r,
        PadButton.start => RetroPad.start,
        PadButton.select => RetroPad.select,
        _ => 0,
      };
    }
    _core.setPortPad(port, mask);
  }

  @override
  void runFrame() {
    _core.runFrame();
    _frame = _core.frame;
  }

  @override
  Uint8List saveState() => _core.saveState();

  @override
  void loadState(Uint8List data) {
    if (!_core.loadState(data)) {
      throw const FormatException('The core could not read this save state.');
    }
    _core.runFrame();
    _frame = _core.frame;
  }

  @override
  Uint8List exportSaveFile() => _core.exportSaveRam();

  @override
  void importSaveFile(Uint8List data) => _core.importSaveRam(data);

  @override
  bool validateCheat(String code, String format) =>
      validateCheatCode(code, format);

  @override
  void setCheats(List<Cheat> enabled) {
    _core.setCheats([
      for (final c in enabled)
        c.code
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .join('+'),
    ]);
  }

  @override
  RetroAchievementsClient get achievements => _core.achievements;

  @override
  int get frameAddress => _core.frameAddress;

  @override
  void setStick(double x, double y) => _core.setAnalog(0, x, y);

  @override
  void setPlayerStick(int port, double x, double y) =>
      _core.setPortAnalog(port, 0, x, y);

  @override
  void setTouch(double x, double y, {required bool down}) =>
      _core.setPointer(x, y, down: down);

  @override
  set respectSilentMode(bool value) => _core.respectSilentMode = value;

  @override
  set microphone(bool value) => _core.microphone = value;

  @override
  set micBlow(bool value) => _core.micBlow = value;

  @override
  void configureAudio({
    required bool respectSilent,
    required bool mix,
    required bool pauseOthers,
  }) => _core.configureAudio(
    respectSilent: respectSilent,
    mix: mix,
    pauseOthers: pauseOthers,
  );
  @override
  void startAudio() => _core.startAudio();
  @override
  void pauseAudio() => _core.pauseAudio();

  @override
  Uint8List get systemRam => _core.systemRam;

  @override
  bool get supportsLink => system == GameSystem.gba;

  @override
  int linkHost() => _core.linkHost();

  @override
  bool linkJoin(String host, int port) => _core.linkJoin(host, port);

  @override
  void linkClose() => _core.linkClose();

  @override
  int get linkState => _core.linkState;

  @override
  double get sampleRate => _core.sampleRate;

  @override
  set capturingAudio(bool on) => _core.capturingAudio = on;

  @override
  Int16List takeCapturedAudio() => _core.takeCapturedAudio();
  @override
  set muted(bool value) => _core.muted = value;

  @override
  set audioSpeed(double value) => _core.speed = value;

  @override
  void dispose() => _core.unload();
}
