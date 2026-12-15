import 'dart:typed_data';

import 'package:orbit_cores/orbit_cores.dart' show RetroAchievementsClient;

import '../models/models.dart';
import 'retro_core.dart';

abstract class EmulatorCore {
  bool get onlineSession => false;

  GameSystem get system;
  int get width;
  int get height;

  Uint8List get frameBuffer;

  void load(Uint8List rom);
  void setPressed(Set<PadButton> buttons);

  void setPlayerPressed(int port, Set<PadButton> buttons) {
    if (port == 0) setPressed(buttons);
  }

  void setPlayerStick(int port, double x, double y) {
    if (port == 0) setStick(x, y);
  }

  RetroAchievementsClient? get achievements => null;

  int get frameAddress => 0;

  void setStick(double x, double y) {}
  void runFrame();

  Uint8List saveState();

  void loadState(Uint8List data);

  Uint8List exportSaveFile();
  void importSaveFile(Uint8List data);

  bool validateCheat(String code, String format);
  void setCheats(List<Cheat> enabled);

  double get fps => 60;

  void setTouch(double x, double y, {required bool down}) {}

  void reset() {}

  void startAudio() {}
  void pauseAudio() {}

  Uint8List get systemRam => Uint8List(0);

  double get sampleRate => 32768;

  set capturingAudio(bool on) {}

  Int16List takeCapturedAudio() => Int16List(0);

  bool get supportsLink => false;

  int linkHost() => -1;
  bool linkJoin(String host, int port) => false;
  void linkClose() {}

  int get linkState => 0;
  set muted(bool value) {}

  /// How fast the sound plays, 0.5 to 1.
  set audioSpeed(double value) {}

  set respectSilentMode(bool value) {}

  set microphone(bool value) {}

  set micBlow(bool value) {}

  void configureAudio({
    required bool respectSilent,
    required bool mix,
    required bool pauseOthers,
  }) {}

  void dispose() {}
}

/// Null when the core cannot open the file.
EmulatorCore? createCore(
  GameSystem system,
  Uint8List rom, {
  String? path,
  String? systemDirectory,
  Map<String, String> options = const {},
  (Uint8List, String)? slot2,
}) {
  if (system == GameSystem.nds && !looksLikeDsGame(rom)) return null;
  return RetroEmulatorCore.tryLoad(
    system,
    rom,
    path: path,
    systemDirectory: systemDirectory,
    options: options,
    slot2: slot2,
  );
}

/// melonDS trusts the offsets in the header and crashes when they point
/// outside the file.
bool looksLikeDsGame(Uint8List rom) {
  if (rom.length < 0x200) return false;
  final header = ByteData.sublistView(rom, 0, 0x200);
  int at(int offset) => header.getUint32(offset, Endian.little);
  final arm9 = at(0x20), arm9Size = at(0x2C);
  final arm7 = at(0x30), arm7Size = at(0x3C);
  return arm9 >= 0x200 &&
      arm9Size > 0 &&
      arm9 + arm9Size <= rom.length &&
      arm7 + arm7Size <= rom.length &&
      at(0x68) < rom.length;
}

bool validateCheatCode(String code, String format) {
  final lines = code
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty);
  if (lines.isEmpty) return false;
  for (final l in lines) {
    final compact = l.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final ok = switch (format) {
      'Game Genie (6)' => RegExp(r'^[A-Z]{6}$').hasMatch(compact),
      'Game Genie (8)' => RegExp(r'^[A-Z]{8}$').hasMatch(compact),
      'Game Genie' => RegExp(r'^[0-9A-Z]{6,9}$').hasMatch(compact),
      _ => RegExp(r'^[0-9A-F]{8,16}$').hasMatch(compact),
    };
    if (!ok) return false;
  }
  return true;
}
