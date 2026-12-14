import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;

class PatchException implements Exception {
  const PatchException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class Patcher {
  static bool supports(String fileName) {
    final n = fileName.toLowerCase();
    return n.endsWith('.ips') || n.endsWith('.bps');
  }

  static Uint8List apply(Uint8List rom, Uint8List patch) {
    if (_starts(patch, 'PATCH')) return applyIps(rom, patch);
    if (_starts(patch, 'BPS1')) return applyBps(rom, patch);
    throw const PatchException('This isn’t an IPS or BPS patch.');
  }

  static bool verifies(Uint8List patch) => _starts(patch, 'BPS1');

  static bool _starts(Uint8List b, String magic) {
    if (b.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (b[i] != magic.codeUnitAt(i)) return false;
    }
    return true;
  }

  static const _maxSize = 64 << 20;

  static Uint8List applyIps(Uint8List rom, Uint8List patch) {
    var out = Uint8List.fromList(rom);
    var size = rom.length;
    var p = 5;
    int read(int n) {
      if (p + n > patch.length) {
        throw const PatchException('The patch file is cut short.');
      }
      var v = 0;
      for (var i = 0; i < n; i++) {
        v = (v << 8) | patch[p++];
      }
      return v;
    }

    void ensure(int end) {
      if (end > _maxSize) throw const PatchException('The patch is damaged.');
      if (end > out.length) {
        final grown = Uint8List(end)..setAll(0, out);
        out = grown;
      }
      if (end > size) size = end;
    }

    while (true) {
      if (p + 3 <= patch.length &&
          patch[p] == 0x45 &&
          patch[p + 1] == 0x4F &&
          patch[p + 2] == 0x46) {
        p += 3;
        break;
      }
      final offset = read(3);
      final length = read(2);
      if (length == 0) {
        final count = read(2);
        final value = read(1);
        ensure(offset + count);
        out.fillRange(offset, offset + count, value);
      } else {
        if (p + length > patch.length) {
          throw const PatchException('The patch file is cut short.');
        }
        ensure(offset + length);
        out.setRange(offset, offset + length, patch, p);
        p += length;
      }
    }
    if (p + 3 == patch.length) size = read(3);
    return Uint8List.sublistView(out, 0, size);
  }

  static Uint8List applyBps(Uint8List rom, Uint8List patch) {
    if (patch.length < 4 + 12) {
      throw const PatchException('The patch file is cut short.');
    }
    final end = patch.length - 12;
    int u32(int at) =>
        patch[at] |
        (patch[at + 1] << 8) |
        (patch[at + 2] << 16) |
        (patch[at + 3] << 24);
    final sourceCrc = u32(end);
    final targetCrc = u32(end + 4);
    final patchCrc = u32(end + 8);
    if (getCrc32(Uint8List.sublistView(patch, 0, end + 8)) != patchCrc) {
      throw const PatchException('The patch file is damaged.');
    }
    if (getCrc32(rom) != sourceCrc) {
      throw const PatchException(
        'This patch is for a different version of the game. Find the '
        'version the patch notes name (often a specific region or revision).',
      );
    }
    var p = 4;
    int number() {
      var data = 0, shift = 1;
      while (true) {
        if (p >= end) throw const PatchException('The patch is damaged.');
        final x = patch[p++];
        data += (x & 0x7F) * shift;
        if (x & 0x80 != 0) break;
        shift <<= 7;
        data += shift;
      }
      return data;
    }

    final sourceSize = number();
    final targetSize = number();
    final metadata = number();
    p += metadata;
    if (sourceSize != rom.length || targetSize > _maxSize) {
      throw const PatchException('The patch is damaged.');
    }
    final out = Uint8List(targetSize);
    var o = 0, sourceRel = 0, targetRel = 0;
    void check(bool ok) {
      if (!ok) throw const PatchException('The patch is damaged.');
    }

    while (p < end) {
      final data = number();
      final command = data & 3;
      final length = (data >> 2) + 1;
      check(o + length <= targetSize);
      switch (command) {
        case 0:
          check(o + length <= rom.length);
          out.setRange(o, o + length, rom, o);
        case 1:
          check(p + length <= end);
          out.setRange(o, o + length, patch, p);
          p += length;
        case 2:
          final d = number();
          sourceRel += (d & 1 != 0 ? -1 : 1) * (d >> 1);
          check(sourceRel >= 0 && sourceRel + length <= rom.length);
          out.setRange(o, o + length, rom, sourceRel);
          sourceRel += length;
        default:
          final d = number();
          targetRel += (d & 1 != 0 ? -1 : 1) * (d >> 1);
          check(targetRel >= 0 && targetRel < o + length);
          for (var i = 0; i < length; i++) {
            out[o + i] = out[targetRel++];
          }
      }
      o += length;
    }
    if (getCrc32(out) != targetCrc) {
      throw const PatchException('The patched game didn’t check out.');
    }
    return out;
  }
}
