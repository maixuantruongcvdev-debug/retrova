import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/emulator_core.dart';
import 'replay_buffer.dart';

class ClipExporter {
  static const _channel = MethodChannel('orbit/clip');
  static const outputRate = 48000;

  static Future<String?> export({
    required EmulatorCore core,
    required ReplayBuffer buffer,
    required Future<ui.Image?> Function() render,
    required String path,
    int seconds = 15,
    void Function(double)? progress,
  }) async {
    final plan = buffer.plan((seconds * core.fps).round());
    if (plan == null || plan.inputs.length <= plan.skip) return null;
    final now = core.saveState();
    final step = core.fps > 45 ? 2 : 1;
    var began = false;
    // Loading a state also runs one frame. That is the first frame of the
    // replay, so it needs the first input, and the loops go on from the second.
    void rewind() {
      plan.inputs.first.applyTo(core);
      core.loadState(plan.state);
    }

    try {
      core.capturingAudio = true;
      rewind();
      for (var i = 1; i < plan.inputs.length; i++) {
        if (i == plan.skip) core.takeCapturedAudio();
        plan.inputs[i].applyTo(core);
        core.runFrame();
      }
      final pcm = resample(
        core.takeCapturedAudio(),
        core.sampleRate,
        outputRate.toDouble(),
      );
      began =
          await _channel.invokeMethod<bool>('begin', {
            'path': path,
            'fps': core.fps / step,
            'sampleRate': outputRate.toDouble(),
            'pcm': pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes),
          }) ??
          false;
      if (!began) return null;
      rewind();
      final frames = plan.inputs.length - plan.skip;
      for (var i = 1; i < plan.inputs.length; i++) {
        plan.inputs[i].applyTo(core);
        core.runFrame();
        final n = i - plan.skip;
        if (n < 0 || n % step != 0) continue;
        final image = await render();
        if (image == null) continue;
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final w = image.width, h = image.height;
        image.dispose();
        if (data == null) continue;
        await _channel.invokeMethod<bool>('frame', {
          'rgba': data.buffer.asUint8List(),
          'width': w,
          'height': h,
        });
        progress?.call(n / frames);
        if (kDebugMode && n % 120 == 0) debugPrint('Clip: frame $n of $frames');
      }
      core.takeCapturedAudio();
      return await _channel.invokeMethod<String>('finish');
    } on PlatformException catch (e) {
      debugPrint('Clip: ${e.message}');
      if (began) await _channel.invokeMethod<void>('cancel');
      return null;
    } finally {
      core.capturingAudio = false;
      core.takeCapturedAudio();
      core.loadState(now);
    }
  }

  static Future<void> preview(String path) =>
      _channel.invokeMethod<void>('preview', {'path': path});

  static Int16List resample(Int16List stereo, double from, double to) {
    final frames = stereo.length ~/ 2;
    if (frames == 0 || from == to) return stereo;
    final outFrames = (frames * to / from).floor();
    final out = Int16List(outFrames * 2);
    for (var i = 0; i < outFrames; i++) {
      final pos = i * from / to;
      final a = pos.floor();
      final b = a + 1 < frames ? a + 1 : a;
      final t = pos - a;
      for (var c = 0; c < 2; c++) {
        out[i * 2 + c] =
            (stereo[a * 2 + c] + (stereo[b * 2 + c] - stereo[a * 2 + c]) * t)
                .round();
      }
    }
    return out;
  }
}
