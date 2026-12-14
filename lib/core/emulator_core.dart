import 'dart:convert';
import 'dart:math' as math;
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

EmulatorCore createCore(
  GameSystem system,
  Uint8List rom, {
  String? path,
  String? systemDirectory,
  Map<String, String> options = const {},
  (Uint8List, String)? slot2,
}) =>
    RetroEmulatorCore.tryLoad(
      system,
      rom,
      path: path,
      systemDirectory: systemDirectory,
      options: options,
      slot2: slot2,
    ) ??
    (DemoCore(system)..load(rom));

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

class DemoCore extends EmulatorCore {
  DemoCore(this.system)
    : width = system.screenSize.width.toInt(),
      height = (system.screenSize.height * (system.hasDualScreen ? 2 : 1))
          .toInt() {
    frameBuffer = Uint8List(width * height * 4);
    _stars = List.generate(60, (i) {
      final r = math.Random(i * 31 + system.index);
      return [
        r.nextDouble() * width,
        r.nextDouble() * height,
        0.3 + r.nextDouble() * 1.6,
      ];
    });
  }

  @override
  final GameSystem system;
  @override
  final int width;
  @override
  final int height;
  @override
  late final Uint8List frameBuffer;

  final Uint8List _ram = Uint8List(256);
  Uint8List _battery = Uint8List(64);
  late List<List<double>> _stars;
  Set<PadButton> _pressed = {};
  List<Cheat> _cheats = [];

  double _x = 40, _y = 60, _vx = 0, _vy = 0;
  int _frame = 0;
  int _score = 0;
  int _seed = 1;

  @override
  void load(Uint8List rom) {
    var h = 17;
    for (var i = 0; i < rom.length; i += math.max(1, rom.length ~/ 512)) {
      h = (h * 31 + rom[i]) & 0x7fffffff;
    }
    _seed = h;
    _ram[0x01] = h & 0x07;
    _x = width / 3;
    _y = height / 2;
  }

  @override
  void setPressed(Set<PadButton> buttons) => _pressed = buttons;

  @override
  void runFrame() {
    _applyCheats();
    final boost = _pressed.contains(PadButton.a) || _ram[0x02] > 0 ? 2.2 : 1.0;
    const accel = 0.35;
    if (_pressed.contains(PadButton.left)) _vx -= accel;
    if (_pressed.contains(PadButton.right)) _vx += accel;
    if (_pressed.contains(PadButton.up)) _vy -= accel;
    if (_pressed.contains(PadButton.down)) _vy += accel;
    _vx *= 0.9;
    _vy *= 0.9;
    _x = (_x + _vx * boost).clamp(6, width - 6);
    _y = (_y + _vy * boost).clamp(6, height - 6);
    if (_pressed.contains(PadButton.b)) _ram[0x01] = (_frame ~/ 8) & 0x07;
    _frame++;
    if (_frame % 30 == 0) {
      _score++;
      _battery[0] = _score & 0xff;
      _battery[1] = (_score >> 8) & 0xff;
    }
    for (final s in _stars) {
      s[0] -= s[2] * (1 + _vx.abs() * 0.2);
      if (s[0] < 0) s[0] += width;
    }
    _render();
  }

  static const _palettes = [
    [0x2E, 0xE6, 0xD6],
    [0xFF, 0xB5, 0x47],
    [0xFF, 0x5D, 0x6C],
    [0x9B, 0x8C, 0xFF],
    [0x3D, 0xDC, 0x97],
    [0x60, 0xA5, 0xFA],
    [0xF4, 0x72, 0xB6],
    [0xFF, 0xFF, 0xFF],
  ];

  void _render() {
    final fb = frameBuffer;
    final bg = [
      (_seed >> 3) & 0x1f,
      (_seed >> 9) & 0x1f,
      0x22 + ((_seed >> 15) & 0x1f),
    ];
    for (var i = 0; i < fb.length; i += 4) {
      fb[i] = bg[0];
      fb[i + 1] = bg[1];
      fb[i + 2] = bg[2];
      fb[i + 3] = 255;
    }
    for (final s in _stars) {
      final v = (120 + s[2] * 80).clamp(0, 255).toInt();
      _px(s[0].toInt(), s[1].toInt(), v, v, v);
    }
    final pr = height / 4;
    final pcx = width * 0.78, pcy = height * 0.3;
    for (var y = (pcy - pr).floor(); y <= pcy + pr; y++) {
      for (var x = (pcx - pr).floor(); x <= pcx + pr; x++) {
        final d = math.sqrt((x - pcx) * (x - pcx) + (y - pcy) * (y - pcy));
        if (d <= pr) {
          final shade = (1 - (x - pcx + pr) / (2 * pr)) * 0.6 + 0.4;
          _px(
            x,
            y,
            (0x2E * shade).toInt(),
            (0x90 * shade).toInt(),
            (0xB8 * shade).toInt(),
          );
        } else if ((d - pr * 1.45).abs() < 0.8 && (y - pcy).abs() < pr * 0.35) {
          _px(x, y, 0xFF, 0xB5, 0x47);
        }
      }
    }
    final c = _palettes[_ram[0x01] & 0x07];
    final sx = _x.toInt(), sy = _y.toInt();
    for (var dy = -4; dy <= 4; dy++) {
      final span = 6 - dy.abs();
      for (var dx = -span; dx <= span ~/ 2; dx++) {
        _px(sx + dx, sy + dy, c[0], c[1], c[2]);
      }
    }
    if (_frame.isEven) {
      for (var dy = -1; dy <= 1; dy++) {
        _px(sx - 7, sy + dy, 0xFF, 0xB5, 0x47);
        _px(sx - 8, sy + dy, 0xFF, 0x5D, 0x6C);
      }
    }
    final bar = (_score % width);
    for (var x = 0; x < bar; x++) {
      _px(x, height - 2, 0x2E, 0xE6, 0xD6);
      _px(x, height - 1, 0x2E, 0xE6, 0xD6);
    }
    if (system.hasDualScreen) {
      for (var x = 0; x < width; x++) {
        _px(x, height ~/ 2, 0, 0, 0);
      }
    }
  }

  void _px(int x, int y, int r, int g, int b) {
    if (x < 0 || y < 0 || x >= width || y >= height) return;
    final i = (y * width + x) * 4;
    frameBuffer[i] = r;
    frameBuffer[i + 1] = g;
    frameBuffer[i + 2] = b;
  }

  (int, int)? _decode(String code) {
    final hex = code.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');
    if (hex.length < 4) return null;
    final v = int.parse(hex.substring(hex.length - 2), radix: 16);
    final a = int.parse(
      hex.substring(hex.length - 4, hex.length - 2),
      radix: 16,
    );
    return (a, v);
  }

  @override
  bool validateCheat(String code, String format) =>
      validateCheatCode(code, format);

  @override
  void setCheats(List<Cheat> enabled) => _cheats = enabled;

  void _applyCheats() {
    for (final c in _cheats) {
      for (final line in c.code.split('\n')) {
        final isLetters = RegExp(r'[G-Z]', caseSensitive: false).hasMatch(line);
        final hex = isLetters
            ? line.codeUnits
                  .fold<int>(0, (h, u) => (h * 33 + u) & 0xffff)
                  .toRadixString(16)
                  .padLeft(4, '0')
            : line;
        final d = _decode(hex);
        if (d != null) _ram[d.$1] = d.$2;
      }
    }
  }

  @override
  Uint8List saveState() => Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'x': _x,
        'y': _y,
        'vx': _vx,
        'vy': _vy,
        'frame': _frame,
        'score': _score,
        'ram': base64Encode(_ram),
        'stars': _stars,
      }),
    ),
  );

  @override
  void loadState(Uint8List data) {
    final j = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
    _x = (j['x'] as num).toDouble();
    _y = (j['y'] as num).toDouble();
    _vx = (j['vx'] as num).toDouble();
    _vy = (j['vy'] as num).toDouble();
    _frame = j['frame'];
    _score = j['score'];
    _ram.setAll(0, base64Decode(j['ram']));
    _stars = (j['stars'] as List)
        .map((s) => (s as List).map((v) => (v as num).toDouble()).toList())
        .toList();
    _render();
  }

  @override
  Uint8List exportSaveFile() => Uint8List.fromList(_battery);

  @override
  void importSaveFile(Uint8List data) {
    _battery = Uint8List.fromList(data);
    if (_battery.length >= 2) _score = _battery[0] | (_battery[1] << 8);
  }
}
