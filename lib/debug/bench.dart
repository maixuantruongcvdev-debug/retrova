import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../core/emulator_core.dart';
import '../data/store.dart';
import '../models/models.dart';

const benchSeconds = int.fromEnvironment('ORBIT_BENCH');

abstract interface class BenchTarget {
  EmulatorCore get core;
  Future<void> benchExit();
}

class _Stats {
  _Stats(this.game);
  final Game game;
  final sw = Stopwatch();
  int frames = 0;
  double wall = 0;
  int jank = 0;
  int clamped = 0;
  final costs = <double>[];
  int maxRss = 0;
}

class Bench {
  static _Stats? _now;
  static BenchTarget? screen;

  static Set<PadButton> input = const {};

  static void elapsed(double dt) {
    final s = _now;
    if (s == null || !s.sw.isRunning || s.sw.elapsedMilliseconds < 3000) {
      return;
    }
    s.wall += dt;
    if (dt > 2.5 / 60) s.jank++;
    if (dt > 0.1) s.clamped++;
  }

  static void ran(int frames, int micros) {
    final s = _now;
    if (s == null || !s.sw.isRunning || s.sw.elapsedMilliseconds < 3000) {
      return;
    }
    s.frames += frames;
    if (frames > 0) s.costs.add(micros / 1000 / frames);
  }

  static Future<void> run(
    OrbitStore store,
    GlobalKey<NavigatorState> navigator,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 4));
    final out = File('${store.root.path}/bench.json');
    final results = <Map<String, Object?>>[];
    final games = [...store.games]
      ..sort((a, b) => a.system.index.compareTo(b.system.index));
    for (final g in games) {
      final s = _Stats(g)..sw.start();
      _now = s;
      screen = null;
      unawaited(navigator.currentState!.pushNamed('/play/${g.id}'));
      final script = _script(g.system);
      final rss = Timer.periodic(const Duration(seconds: 1), (_) {
        s.maxRss = max(s.maxRss, ProcessInfo.currentRss);
      });
      await Future<void>.delayed(Duration(seconds: 3 + benchSeconds));
      script.cancel();
      rss.cancel();
      input = const {};
      s.sw.stop();
      final r = <String, Object?>{
        'system': g.system.name,
        'game': g.name,
        'core': g.system.coreName,
      };
      final target = screen;
      if (target == null) {
        r['error'] = 'game did not start';
      } else {
        final core = target.core;
        final fps = core.fps;
        final costs = [...s.costs]..sort();
        double pct(double p) =>
            costs.isEmpty ? 0 : costs[((costs.length - 1) * p).round()];
        r.addAll({
          'fps': fps,
          'speed': s.wall == 0 ? 0 : s.frames / (s.wall * fps),
          'budgetMs': 1000 / fps,
          'costP50Ms': pct(0.5),
          'costP95Ms': pct(0.95),
          'costMaxMs': pct(1),
          'jankTicks': s.jank,
          'lostTimeTicks': s.clamped,
          'seconds': s.wall,
          'maxRssMB': s.maxRss >> 20,
        });
        final t = Stopwatch()..start();
        final state = core.saveState();
        int replay() {
          var h = 0;
          for (var i = 0; i < 60; i++) {
            core.setPressed({
              if (i % 4 < 2) PadButton.a,
              if (i % 20 < 10) PadButton.right,
            });
            core.runFrame();
          }
          final f = core.frameBuffer;
          for (var i = 0; i < f.length; i += 7) {
            h = (h * 31 + f[i]) & 0x3fffffff;
          }
          return h;
        }

        var loaded = false;
        var same = false;
        try {
          core.setPressed(const {});
          core.loadState(state);
          final first = replay();
          core.setPressed(const {});
          core.loadState(state);
          loaded = state.isNotEmpty;
          same = replay() == first;
        } on FormatException catch (e) {
          r['stateError'] = '$e';
        }
        r['stateKB'] = state.length >> 10;
        r['stateOk'] = loaded;
        r['stateStable'] = same;
        r['stateMs'] = t.elapsedMilliseconds;
        await target.benchExit();
      }
      results.add(r);
      await out.writeAsString(
        const JsonEncoder.withIndent('  ').convert(results),
      );
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    _now = null;
    await out.writeAsString(
      const JsonEncoder.withIndent('  ').convert([
        ...results,
        {'done': true},
      ]),
    );
  }

  static Timer _script(GameSystem system) {
    final rnd = Random(1);
    const dirs = [
      PadButton.left,
      PadButton.right,
      PadButton.up,
      PadButton.down,
    ];
    var step = 0;
    return Timer.periodic(const Duration(milliseconds: 250), (_) {
      step++;
      final pressed = <PadButton>{};
      if (step % 12 == 0) pressed.add(PadButton.start);
      if (step.isOdd) pressed.add(PadButton.a);
      if (step % 3 == 0) pressed.add(PadButton.b);
      pressed.add(dirs[(step ~/ 6 + rnd.nextInt(2)) % 4]);
      input = pressed;
    });
  }
}
