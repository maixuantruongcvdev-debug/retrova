import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:orbit_cores/orbit_cores.dart' show SharedFlag;

import '../core/core_options.dart';
import '../core/emulator_core.dart';
import '../models/models.dart';
import '../platform/windows.dart';
import 'store.dart';

/// Makes a cover for every game without artwork from the game's own title
/// screen. Each game runs unseen and silent for a few seconds in another
/// isolate. Save files are never read or written, and nothing is downloaded.
///
/// The cores keep their state in globals, so this must not run while a game
/// is open: [hold] before loading a core, [release] after unloading it.
class CoverMaker {
  CoverMaker._();
  static final instance = CoverMaker._();

  static const _size = 960.0;
  static const _maxRom = 128 * 1024 * 1024;

  /// A damaged game can run very slowly; the others should not wait for it.
  static const _longest = Duration(seconds: 20);

  final _stop = SharedFlag();
  final _skip = <String>{};
  OrbitStore? _store;
  Future<void>? _loop;
  int _holds = 0;
  bool _hidden = false;

  bool get _blocked => _holds > 0 || _hidden;

  String? _making;

  /// Whether a cover for [game] is being made or waiting its turn.
  bool expects(Game game) =>
      _store != null &&
      !drawn(game) &&
      game.system != GameSystem.n64 &&
      (game.id == _making || !_skip.contains(game.id));

  /// The built-in challenge is one flat colour, so its cover is drawn instead.
  static bool drawn(Game game) => game.id.startsWith('featured-');

  /// Covers count as on their way at once, but the work waits until the app
  /// has opened smoothly.
  void start(OrbitStore store) {
    _store = store;
    store.addListener(_kick);
    _holds++;
    Timer(const Duration(seconds: 2), release);
  }

  Future<void> hold() async {
    _holds++;
    _stop.value = true;
    await _loop;
  }

  void release() {
    if (_holds > 0) _holds--;
    _kick();
  }

  set hidden(bool value) {
    _hidden = value;
    if (value) {
      _stop.value = true;
    } else {
      _kick();
    }
  }

  void _kick() {
    if (_store == null || _loop != null || _blocked) return;
    _stop.value = false;
    _loop = _run(_store!).whenComplete(() {
      _loop = null;
      if (_store != null && !_blocked && _next(_store!) != null) _kick();
    });
  }

  Game? _next(OrbitStore store) {
    // The games just added are the ones being looked at.
    final games = [...store.games]
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    for (final g in games) {
      if (g.artworkPath != null ||
          drawn(g) ||
          store.previews.contains(g.id) ||
          _skip.contains(g.id)) {
        continue;
      }
      return g;
    }
    return null;
  }

  Future<void> _run(OrbitStore store) async {
    while (!_blocked) {
      final game = _next(store);
      if (game == null) return;
      // Marked up front so a game that fails is not tried again and again.
      _skip.add(game.id);
      _making = game.id;
      try {
        await _make(store, game);
      } on Object catch (e) {
        store.log('Cover for ${game.name}: $e');
      }
      _making = null;
      if (!store.previews.contains(game.id)) store.coversChanged();
    }
  }

  Future<void> _make(OrbitStore store, Game game) async {
    final rom = store.romFile(game);
    if (!await rom.exists()) return;

    // A core can crash the whole app on a bad file. The mark is written before
    // the attempt, so the same game cannot crash every launch.
    final mark = File('${store.previewsDir.path}/${game.id}.try');
    final tries = await mark.exists()
        ? int.tryParse(await mark.readAsString()) ?? 0
        : 0;
    if (tries >= 2) return;

    _Shot? shot;
    final length = await rom.length();
    // N64 draws through OpenGL on the main thread; its cover comes from play.
    if (game.system != GameSystem.n64 && length <= _maxRom) {
      if (!await OrbitWindows.instance.claim(game.system)) return;
      try {
        await mark.writeAsString('${tries + 1}', flush: true);
        final head = await _read(rom, 0, 0x150);
        final job = _Job(
          system: game.system,
          path: rom.path,
          systemDirectory: store.systemDir.path,
          options: coreOptions(game, head, store.settings),
          stop: _stop.address,
        );
        shot = await _captureAside(job);
      } finally {
        await OrbitWindows.instance.release(game.system);
      }
      if (_stop.value) {
        // Interrupted, not failed: try again later.
        if (await mark.exists()) await mark.delete();
        _skip.remove(game.id);
        return;
      }
    }
    if (shot != null) {
      final image = await _decode(shot.rgba, shot.width, shot.height);
      await store.savePreview(game.id, await compose(image));
      image.dispose();
    } else if (game.system == GameSystem.nds) {
      final icon = await _dsIcon(rom);
      if (icon != null) {
        await store.savePreview(game.id, await compose(icon, icon: true));
        icon.dispose();
      }
    }
    if (!store.previews.contains(game.id)) {
      final state = store.statesFor(game.id).firstOrNull;
      final thumb = state == null ? null : store.stateThumb(state);
      if (thumb != null && await thumb.exists()) {
        final codec = await ui.instantiateImageCodec(await thumb.readAsBytes());
        final frame = (await codec.getNextFrame()).image;
        await keepFrame(store, game, frame);
        frame.dispose();
        codec.dispose();
      }
    }
    // Nothing worth showing keeps its mark until the game is played.
    if (store.previews.contains(game.id)) {
      if (await mark.exists()) await mark.delete();
    } else {
      await mark.writeAsString('2', flush: true);
    }
  }

  // Static, so the closure carries only the job to the other isolate.
  static Future<_Shot?> _captureAside(_Job job) =>
      Isolate.run(() => _capture(job));

  /// Uses the picture on screen when a game without a cover is closed.
  Future<void> keepFrame(OrbitStore store, Game game, ui.Image? frame) async {
    if (frame == null ||
        drawn(game) ||
        game.artworkPath != null ||
        store.previews.contains(game.id)) {
      return;
    }
    final data = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return;
    final shot = _Shot.of(
      game.system,
      data.buffer.asUint8List(),
      frame.width,
      frame.height,
    );
    if (shot.interest < _Shot.blank) return;
    final image = await _decode(shot.rgba, shot.width, shot.height);
    await store.savePreview(game.id, await compose(image));
    image.dispose();
  }

  /// A square cover: the whole picture over a blurred copy of itself, so a
  /// wide title screen is not cropped.
  static Future<Uint8List> compose(ui.Image image, {bool icon = false}) async {
    final recorder = ui.PictureRecorder();
    const all = ui.Rect.fromLTWH(0, 0, _size, _size);
    final canvas = ui.Canvas(recorder, all);
    final w = image.width.toDouble(), h = image.height.toDouble();
    final side = math.min(w, h);
    canvas
      ..drawRect(all, ui.Paint()..color = const ui.Color(0xFF000000))
      ..drawImageRect(
        image,
        ui.Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side),
        all.inflate(80),
        ui.Paint()
          ..filterQuality = ui.FilterQuality.low
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: 40,
            sigmaY: 40,
            tileMode: ui.TileMode.clamp,
          ),
      )
      ..drawRect(all, ui.Paint()..color = const ui.Color(0x66000000));
    final width = icon ? _size * 0.6 : _size;
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Rect.fromCenter(
        center: all.center,
        width: width,
        height: width * h / w,
      ),
      ui.Paint()..filterQuality = ui.FilterQuality.none,
    );
    final picture = recorder.endRecording();
    final out = await picture.toImage(_size.toInt(), _size.toInt());
    picture.dispose();
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    return png!.buffer.asUint8List();
  }

  static Future<ui.Image> _decode(Uint8List rgba, int width, int height) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  static Future<Uint8List> _read(File file, int offset, int length) async {
    final f = await file.open();
    try {
      await f.setPosition(offset);
      return await f.read(length);
    } finally {
      await f.close();
    }
  }

  /// The 32 x 32 icon every DS game carries for the console's own menu.
  static Future<ui.Image?> _dsIcon(File rom) async {
    final head = await _read(rom, 0, 0x200);
    if (head.length < 0x200) return null;
    final at = ByteData.sublistView(head).getUint32(0x68, Endian.little);
    if (at == 0 || at + 0x240 > await rom.length()) return null;
    final banner = await _read(rom, at, 0x240);
    final palette = ByteData.sublistView(banner, 0x220);
    final rgba = Uint8List(32 * 32 * 4);
    for (var i = 0; i < 1024; i++) {
      final tile = i ~/ 64, x = tile % 4 * 8 + i % 8;
      final y = tile ~/ 4 * 8 + i % 64 ~/ 8;
      final pair = banner[0x20 + i ~/ 2];
      final index = i.isEven ? pair & 15 : pair >> 4;
      if (index == 0) continue;
      final c = palette.getUint16(index * 2, Endian.little);
      final o = (y * 32 + x) * 4;
      for (var k = 0; k < 3; k++) {
        rgba[o + k] = (c >> (5 * k) & 31) * 255 ~/ 31;
      }
      rgba[o + 3] = 255;
    }
    return rgba.every((b) => b == 0) ? null : _decode(rgba, 32, 32);
  }
}

class _Job {
  const _Job({
    required this.system,
    required this.path,
    required this.systemDirectory,
    required this.options,
    required this.stop,
  });
  final GameSystem system;
  final String path, systemDirectory;
  final Map<String, String> options;
  final int stop;
}

_Shot? _capture(_Job job) {
  final stop = SharedFlag.fromAddress(job.stop);
  final core = createCore(
    job.system,
    File(job.path).readAsBytesSync(),
    path: job.path,
    systemDirectory: job.systemDirectory,
    options: job.options,
  );
  if (core == null) return null;
  try {
    _Shot? best, last;
    var bestScore = _Shot.blank;
    var steady = 0;
    final slow = job.system == GameSystem.nds;
    final frames = slow ? 1200 : 2400;
    // Past this point a game that shows little is waiting for a button.
    final nudge = slow ? 600 : 900;
    final clock = Stopwatch()..start();
    for (var i = 1; i <= frames; i++) {
      if (stop.value) return null;
      if (clock.elapsed > CoverMaker._longest) break;
      if (i > nudge && bestScore < _Shot.good) {
        core.setPressed(i % 180 < 12 ? const {PadButton.start} : const {});
      }
      core.runFrame();
      if (i < 60 || i % 30 != 0 || core.frameBuffer.isEmpty) continue;
      final shot = _Shot.of(
        job.system,
        core.frameBuffer,
        core.width,
        core.height,
      );
      // Title screens hold still; intros and demos move.
      final still = last != null && shot.difference(last) < 4;
      final score = shot.interest * (still ? 1.35 : 1);
      if (score > bestScore) {
        bestScore = score;
        best = shot;
      }
      last = shot;
      // Enough detail, held for three seconds: the title screen. Company
      // logos can do that too, but come in the first ten seconds.
      steady = still && shot.interest > _Shot.good ? steady + 1 : 0;
      if (i >= 600 && steady >= 6) break;
      if (i >= nudge * 5 ~/ 3 && bestScore >= _Shot.good) break;
    }
    return best;
  } finally {
    core.dispose();
  }
}

class _Shot {
  _Shot(this.rgba, this.width, this.height) {
    final colours = <int>{};
    var edges = 0;
    for (var y = 0; y < _rows; y++) {
      for (var x = 0; x < _columns; x++) {
        final o = ((y * height ~/ _rows) * width + x * width ~/ _columns) * 4;
        final r = rgba[o], g = rgba[o + 1], b = rgba[o + 2];
        colours.add(r >> 4 << 8 | g >> 4 << 4 | b >> 4);
        final l = (r * 3 + g * 6 + b) ~/ 10;
        final i = y * _columns + x;
        _light[i] = l;
        if (x > 0 && (l - _light[i - 1]).abs() > 24) edges++;
        if (y > 0 && (l - _light[i - _columns]).abs() > 24) edges++;
      }
    }
    interest =
        math.min(colours.length, 48) / 48 * 0.5 +
        math.min(edges / (_light.length * 0.6), 1) * 0.5;
  }

  /// Copies the pixels. A DS frame holds both screens; the livelier one wins.
  factory _Shot.of(GameSystem system, Uint8List rgba, int width, int height) {
    if (!system.hasDualScreen) {
      return _Shot(
        Uint8List.fromList(Uint8List.sublistView(rgba, 0, width * height * 4)),
        width,
        height,
      );
    }
    final half = height ~/ 2, size = width * half * 4;
    _Shot part(int from) => _Shot(
      Uint8List.fromList(Uint8List.sublistView(rgba, from, from + size)),
      width,
      half,
    );
    final top = part(0), bottom = part(size);
    return bottom.interest > top.interest * 1.5 ? bottom : top;
  }

  static const _columns = 64, _rows = 48;

  /// One flat colour scores just under this.
  static const blank = 0.012;

  /// From here a picture has the detail of a title screen.
  static const good = 0.12;

  final Uint8List rgba;
  final int width, height;
  final _light = Uint8List(_columns * _rows);
  late final double interest;

  double difference(_Shot other) {
    var sum = 0;
    for (var i = 0; i < _light.length; i++) {
      sum += (_light[i] - other._light[i]).abs();
    }
    return sum / _light.length;
  }
}
