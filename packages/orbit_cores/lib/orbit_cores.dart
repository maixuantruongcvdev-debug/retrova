library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'src/host_api.dart';
import 'src/input_bindings.dart' as input;
import 'src/bsnes_bindings.dart' as bsnes;
import 'src/clownmdemu_bindings.dart' as clownmdemu;
import 'src/melonds_bindings.dart' as melonds;
import 'src/mgba_bindings.dart' as mgba;
import 'src/mupen64plus_bindings.dart' as mupen64plus;
import 'src/nestopia_bindings.dart' as nestopia;

final class GamePadState {
  const GamePadState(
    this.buttons,
    this.leftX,
    this.leftY,
    this.rightX,
    this.rightY,
  );
  static const none = GamePadState(0, 0, 0, 0, 0);

  final int buttons;
  final double leftX, leftY, rightX, rightY;

  bool operator [](int bit) => buttons & bit != 0;

  static const south = 1 << 0, east = 1 << 1, west = 1 << 2, north = 1 << 3;
  static const l1 = 1 << 4,
      r1 = 1 << 5,
      l2 = 1 << 6,
      r2 = 1 << 7,
      l3 = 1 << 8,
      r3 = 1 << 9;
  static const start = 1 << 10, select = 1 << 11, home = 1 << 12;
  static const up = 1 << 13, down = 1 << 14, left = 1 << 15, right = 1 << 16;
}

abstract final class GamePads {
  static int get count => input.orbit_pad_count();
  static String name(int index) => input.orbitPadName(index);
  static GamePadState read(int index) => index >= count
      ? GamePadState.none
      : GamePadState(
          input.orbit_pad_buttons(index),
          input.orbit_pad_axis(index, 0),
          input.orbit_pad_axis(index, 1),
          input.orbit_pad_axis(index, 2),
          input.orbit_pad_axis(index, 3),
        );
}

abstract final class RetroPad {
  static const b = 1 << 0;
  static const y = 1 << 1;
  static const select = 1 << 2;
  static const start = 1 << 3;
  static const up = 1 << 4;
  static const down = 1 << 5;
  static const left = 1 << 6;
  static const right = 1 << 7;
  static const a = 1 << 8;
  static const x = 1 << 9;
  static const l = 1 << 10;
  static const r = 1 << 11;
  static const l2 = 1 << 12;
  static const r2 = 1 << 13;
  static const l3 = 1 << 14;
  static const r3 = 1 << 15;
}

/// A flag in native memory, so another isolate can be asked to stop while it
/// is busy in a loop.
class SharedFlag {
  SharedFlag() : _p = calloc<Uint8>();
  SharedFlag.fromAddress(int address) : _p = Pointer.fromAddress(address);

  final Pointer<Uint8> _p;
  int get address => _p.address;
  bool get value => _p.value != 0;
  set value(bool on) => _p.value = on ? 1 : 0;
}

class RetroCore {
  RetroCore._(this.name, this._api, {Map<String, String> defaults = const {}})
    : _defaults = defaults;

  static final mgbaCore = RetroCore._('mGBA', mgba.api);

  static final nestopiaCore = RetroCore._(
    'Nestopia',
    nestopia.api,
    defaults: const {
      'nestopia_blargg_ntsc_filter': 'disabled',
    },
  );

  static final clownmdemuCore = RetroCore._('clownmdemu', clownmdemu.api);

  static final bsnesCore = RetroCore._('bsnes', bsnes.api);

  static final melondsCore = RetroCore._(
    'melonDS',
    melonds.api,
    defaults: const {
      'melonds_boot_directly': 'enabled',
      'melonds_console_mode': 'DS',
      'melonds_screen_layout': 'Top/Bottom',
      'melonds_touch_mode': 'Touch',
      'melonds_threaded_renderer': 'enabled',
    },
  );

  static final mupen64plusCore = RetroCore._(
    'Mupen64Plus',
    mupen64plus.api,
    defaults: const {
      'mupen64plus-cpucore': 'cached_interpreter',
      'mupen64plus-rdp-plugin': 'gliden64',
      'mupen64plus-rsp-plugin': 'hle',
      'mupen64plus-43screensize': '640x480',
    },
  );

  final String name;
  final HostApi _api;
  final Map<String, String> _defaults;
  bool _loaded = false;
  bool get isLoaded => _loaded;

  void setSystemDirectory(String path) => _withString(path, _api.setSystemDir);

  late final achievements = RetroAchievementsClient._(_api);

  bool get wfcOnline => _api.wfcState() != 0;

  void setOption(String key, String value) {
    final k = key.toNativeUtf8();
    final v = value.toNativeUtf8();
    _api.setOption(k, v);
    malloc
      ..free(k)
      ..free(v);
  }

  bool load(
    Uint8List rom, {
    String? path,
    Map<String, String> options = const {},
    (Uint8List, String)? slot2,
  }) {
    _defaults.forEach(setOption);
    options.forEach(setOption);
    final p = malloc<Uint8>(rom.length);
    final name = path?.toNativeUtf8() ?? nullptr;
    final p2 = slot2 == null ? nullptr : malloc<Uint8>(slot2.$1.length);
    final name2 = slot2?.$2.toNativeUtf8() ?? nullptr;
    try {
      p.asTypedList(rom.length).setAll(0, rom);
      if (slot2 == null) {
        _loaded = _api.load(p, rom.length, name);
      } else {
        p2.asTypedList(slot2.$1.length).setAll(0, slot2.$1);
        _loaded = _api.loadSlot2(
          p,
          rom.length,
          name,
          p2,
          slot2.$1.length,
          name2,
        );
      }
      return _loaded;
    } finally {
      malloc.free(p);
      if (name != nullptr) malloc.free(name);
      if (p2 != nullptr) malloc.free(p2);
      if (name2 != nullptr) malloc.free(name2);
    }
  }

  void unload() {
    _api.unload();
    _loaded = false;
  }

  void reset() => _api.reset();
  void setPad(int mask) => _api.setPad(mask);

  void setPortPad(int port, int mask) => _api.setPortPad(port, mask);

  void setPortAnalog(int port, int stick, double x, double y) =>
      _api.setPortAnalog(
        port,
        stick,
        (x.clamp(-1.0, 1.0) * 0x7fff).round(),
        (y.clamp(-1.0, 1.0) * 0x7fff).round(),
      );

  void setPointer(double x, double y, {required bool down}) =>
      _api.setPointer(_toPointer(x), _toPointer(y), down);

  void setAnalog(int stick, double x, double y) => _api.setAnalog(
    stick,
    (x.clamp(-1.0, 1.0) * 0x7fff).round(),
    (y.clamp(-1.0, 1.0) * 0x7fff).round(),
  );

  static int _toPointer(double v) =>
      ((v.clamp(0.0, 1.0) * 2 - 1) * 0x7fff).round();

  void runFrame() => _api.runFrame();

  int get width => _api.frameWidth();
  int get height => _api.frameHeight();
  double get fps => _api.fps();

  double get sampleRate => _api.sampleRate();

  int get frameAddress => _api.frame().address;

  Uint8List get frame {
    final ptr = _api.frame();
    if (ptr == nullptr) return Uint8List(0);
    return ptr.asTypedList(width * height * 4);
  }

  void startAudio() => _api.audioStart();
  void pauseAudio() => _api.audioPause();
  set muted(bool value) => _api.audioSetMuted(value);
  set volume(double value) => _api.audioSetVolume(value);

  /// How fast the sound plays, 0.5 to 1. The pitch stays the same.
  set speed(double value) => _api.audioSetSpeed(value);

  set microphone(bool value) => _api.setMicrophone(value);

  set micBlow(bool value) => _api.micBlow(value);

  void pushMicSamples(Int16List samples) {
    final p = malloc<Int16>(samples.length);
    p.asTypedList(samples.length).setAll(0, samples);
    _api.micPush(p, samples.length);
    malloc.free(p);
  }

  set respectSilentMode(bool value) => _api.audioRespectSilentMode(value);

  void configureAudio({
    required bool respectSilent,
    required bool mix,
    required bool pauseOthers,
  }) => _api.audioSession(respectSilent, mix, pauseOthers);

  Uint8List saveState() {
    final size = _api.stateSize();
    if (size == 0) return Uint8List(0);
    final p = malloc<Uint8>(size);
    try {
      if (!_api.stateSave(p, size)) return Uint8List(0);
      return Uint8List.fromList(p.asTypedList(size));
    } finally {
      malloc.free(p);
    }
  }

  bool loadState(Uint8List data) {
    if (data.isEmpty) return false;
    final p = malloc<Uint8>(data.length);
    try {
      p.asTypedList(data.length).setAll(0, data);
      return _api.stateLoad(p, data.length);
    } finally {
      malloc.free(p);
    }
  }

  int linkHost([int port = 0]) => _api.linkHost(port);

  bool linkJoin(String host, int port) {
    final h = host.toNativeUtf8();
    try {
      return _api.linkJoin(h, port);
    } finally {
      malloc.free(h);
    }
  }

  void linkClose() => _api.linkClose();

  int get linkState => _api.linkState();
  int get linkPort => _api.linkPort();

  Uint8List get systemRam {
    final size = _api.systemRamSize();
    final p = _api.systemRam();
    if (size == 0 || p == nullptr) return Uint8List(0);
    return p.asTypedList(size);
  }

  set capturingAudio(bool on) => _api.audioCapture(on);

  Int16List takeCapturedAudio() {
    final frames = _api.audioCaptureFrames();
    final p = _api.audioCaptureData();
    final out = frames == 0 || p == nullptr
        ? Int16List(0)
        : Int16List.fromList(p.asTypedList(frames * 2));
    _api.audioCaptureFree();
    return out;
  }

  Uint8List exportSaveRam() {
    final ptr = _api.saveRam();
    final size = _api.saveRamSize();
    if (ptr == nullptr || size == 0) return Uint8List(0);
    final rtc = _api.rtc();
    final rtcSize = rtc == nullptr ? 0 : _api.rtcSize();
    return Uint8List(size + rtcSize)
      ..setAll(0, ptr.asTypedList(size))
      ..setAll(size, rtcSize == 0 ? const <int>[] : rtc.asTypedList(rtcSize));
  }

  void importSaveRam(Uint8List data) {
    final ptr = _api.saveRam();
    final size = _api.saveRamSize();
    if (ptr == nullptr || size == 0) return;
    final n = data.length < size ? data.length : size;
    ptr.asTypedList(size).setRange(0, n, data);
    final rtc = _api.rtc();
    final rtcSize = rtc == nullptr ? 0 : _api.rtcSize();
    if (rtcSize > 0 && data.length == size + rtcSize) {
      rtc.asTypedList(rtcSize).setAll(0, data.sublist(size));
    }
  }

  void setCheats(List<String> codes) {
    _api.cheatsReset();
    for (var i = 0; i < codes.length; i++) {
      final p = codes[i].toNativeUtf8();
      _api.cheatAdd(i, p);
      malloc.free(p);
    }
  }

  static void _withString(String s, void Function(Pointer<Utf8>) f) {
    final p = s.toNativeUtf8();
    f(p);
    malloc.free(p);
  }
}

class RetroAchievementsClient {
  RetroAchievementsClient._(this._api);
  final HostApi _api;
  NativeCallable<Void Function(Int32)>? _callback;

  void start(void Function(int id) onRequest) {
    if (_callback != null) return;
    _callback = NativeCallable<Void Function(Int32)>.listener(onRequest);
    _api.raInit(_callback!.nativeFunction);
  }

  String get userAgentClause => _api.raUserAgentClause().toDartString();

  ({String url, String? post, String? contentType}) request(int id) {
    String? text(Pointer<Utf8> p) => p == nullptr ? null : p.toDartString();
    return (
      url: text(_api.raRequestUrl(id)) ?? '',
      post: text(_api.raRequestPost(id)),
      contentType: text(_api.raRequestContentType(id)),
    );
  }

  void respond(int id, List<int> body, int status) {
    final p = malloc<Uint8>(body.length + 1);
    p.asTypedList(body.length).setAll(0, body);
    p[body.length] = 0;
    _api.raHttpDone(id, p.cast(), body.length, status);
    malloc.free(p);
  }

  void loginWithPassword(String user, String password) =>
      _two(user, password, _api.raLoginPassword);
  void loginWithToken(String user, String token) =>
      _two(user, token, _api.raLoginToken);
  void logout() => _api.raLogout();
  set hardcore(bool value) => _api.raSetHardcore(value);

  bool beginGame(int consoleId, String path, Uint8List rom) {
    final p = path.toNativeUtf8();
    final data = malloc<Uint8>(rom.length);
    data.asTypedList(rom.length).setAll(0, rom);
    try {
      return _api.raBegin(consoleId, p, data, rom.length);
    } finally {
      malloc
        ..free(p)
        ..free(data);
    }
  }

  void endGame() => _api.raUnloadGame();
  void idle() => _api.raIdle();
  void reset() => _api.raReset();

  List<String>? nextEvent() {
    final p = _api.raNextEvent();
    return p == nullptr ? null : p.toDartString().split('\t');
  }

  List<List<String>> achievements() => [
    for (final line in _api.raAchievements().toDartString().split('\n'))
      if (line.isNotEmpty) line.split('\t'),
  ];

  void _two(String a, String b, void Function(Pointer<Utf8>, Pointer<Utf8>) f) {
    final pa = a.toNativeUtf8(), pb = b.toNativeUtf8();
    f(pa, pb);
    malloc
      ..free(pa)
      ..free(pb);
  }
}
