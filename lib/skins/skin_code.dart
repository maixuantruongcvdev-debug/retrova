import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;

import '../models/models.dart';
import 'retro_skins.dart';
import 'skin_decor.dart';
import 'skin_paint.dart';

/// A skin made in Skin Studio as a short text: for links, and for keeping it.
abstract final class SkinCode {
  static const prefix = 's1.';
  static const maxName = 20, maxText = 12, maxSticker = 16;

  /// Longer than any skin with every sticker and every square used.
  static const _longest = 4000;

  static String encode(RetroSkin s) {
    final out = BytesBuilder()
      ..addByte(s.family.index)
      ..addByte((s.finish ?? SkinFinish.matte).index)
      ..addByte(s.pattern.index);
    void color(Color c) {
      final v = c.toARGB32();
      out.add([v >> 16 & 255, v >> 8 & 255, v & 255]);
    }

    void text(String t) {
      final b = utf8.encode(t);
      out
        ..addByte(b.length)
        ..add(b);
    }

    for (final c in [
      s.shell,
      s.shell2,
      s.dpad,
      s.button,
      s.ink,
      s.bezel,
      s.pill,
    ]) {
      color(c);
    }
    out.addByte(s.buttons.length);
    s.buttons.forEach((b, c) {
      out.addByte(b.index);
      color(c);
    });
    text(clean(s.name, maxName));
    text(clean(s.text, maxText));
    _encodeExtras(s.extras, out, color, text);
    return '$prefix${base64Url.encode(out.takeBytes()).replaceAll('=', '')}';
  }

  /// Null when [code] is not a skin. It may come from anybody.
  static RetroSkin? decode(String code, {String id = ''}) {
    if (!code.startsWith(prefix) || code.length > _longest) return null;
    try {
      final data = base64Url.decode(
        base64Url.normalize(code.substring(prefix.length)),
      );
      var at = 0;
      int byte() => data[at++];
      Color color() => Color.fromARGB(255, byte(), byte(), byte());
      String text(int max) {
        final n = byte();
        final t = utf8.decode(data.sublist(at, at + n));
        at += n;
        return clean(t, max);
      }

      final family = RetroFamily.values[byte()];
      final finish = SkinFinish.values[byte()];
      final pattern = SkinPattern.values[byte()];
      final c = [for (var i = 0; i < 7; i++) color()];
      final buttons = <PadButton, Color>{};
      for (var n = byte(); n > 0; n--) {
        buttons[PadButton.values[byte()]] = color();
      }
      final name = text(maxName);
      final printed = text(maxText);
      return RetroSkin.made(
        id: id,
        name: name.isEmpty ? 'My Skin' : name,
        family: family,
        finish: finish,
        pattern: pattern,
        shell: c[0],
        shell2: c[1],
        dpad: c[2],
        button: c[3],
        ink: c[4],
        bezel: c[5],
        pill: c[6],
        buttons: buttons,
        text: printed,
        extras: at < data.length
            ? _decodeExtras(byte, color, text)
            : const SkinExtras(),
      );
    } on RangeError {
      return null;
    } on FormatException {
      return null;
    }
  }

  static int _pack(double v, double from, double to) =>
      ((v - from) / (to - from) * 65535).round().clamp(0, 65535);
  static double _unpack(int v, double from, double to) =>
      from + v / 65535 * (to - from);

  /// Nothing at all for a skin that uses none of them.
  static void _encodeExtras(
    SkinExtras x,
    BytesBuilder out,
    void Function(Color) color,
    void Function(String) text,
  ) {
    final art = x.art == null || x.art!.isEmpty ? null : x.art;
    if (x.buttons == ButtonShape.round &&
        x.dpad == DpadShape.cross &&
        x.scale == 1 &&
        x.turn == 0 &&
        x.strength == 1 &&
        x.light == null &&
        x.cabinet == null &&
        x.stickers.isEmpty &&
        art == null) {
      return;
    }
    void wide(int v) => out.add([v >> 8 & 255, v & 255]);
    out.add([
      x.buttons.index,
      x.dpad.index,
      (x.scale * 100).round(),
      x.turn ~/ 3,
      (x.strength * 100).round(),
      (x.light == null ? 0 : 1) |
          (x.cabinet == null ? 0 : 2) |
          (art == null ? 0 : 4),
    ]);
    if (x.light case final c?) color(c);
    if (x.cabinet case final c?) color(c);
    out.addByte(math.min(x.stickers.length, SkinExtras.maxStickers));
    for (final s in x.stickers.take(SkinExtras.maxStickers)) {
      out.addByte(s.kind.index);
      wide(_pack(s.u, -0.5, 1.5));
      wide(_pack(s.v, -0.5, 2.5));
      wide(_pack(s.size, 0, 1));
      wide(_pack(s.angle % (2 * math.pi), 0, 2 * math.pi) % 65535);
      out.addByte((s.flip ? 1 : 0) | (s.outline ? 2 : 0) | s.font.index << 2);
      color(s.color);
      if (s.kind == StickerKind.text) text(clean(s.text, maxSticker));
    }
    if (art == null) return;
    out.addByte(art.palette.length);
    art.palette.forEach(color);
    // Runs of up to 16 squares, or two squares in a byte when that is shorter.
    final runs = <int>[];
    for (var i = 0; i < art.cells.length;) {
      var n = 1;
      while (n < 16 &&
          i + n < art.cells.length &&
          art.cells[i + n] == art.cells[i]) {
        n++;
      }
      runs.add((n - 1) << 4 | art.cells[i]);
      i += n;
    }
    final pairs = [
      for (var i = 0; i < art.cells.length; i += 2)
        art.cells[i] << 4 | (i + 1 < art.cells.length ? art.cells[i + 1] : 0),
    ];
    final short = runs.length < pairs.length;
    out
      ..addByte(short ? 1 : 0)
      ..add(short ? runs : pairs);
  }

  static SkinExtras _decodeExtras(
    int Function() byte,
    Color Function() color,
    String Function(int max) text,
  ) {
    int wide() => byte() << 8 | byte();
    final buttons = ButtonShape.values[byte()];
    final dpad = DpadShape.values[byte()];
    final scale = (byte() / 100).clamp(
      SkinExtras.minScale,
      SkinExtras.maxScale,
    );
    final turn = byte() * 3 % 360;
    final strength = (byte() / 100).clamp(0.0, 1.0);
    final has = byte();
    final light = has & 1 == 0 ? null : color();
    final cabinet = has & 2 == 0 ? null : color();
    final count = byte();
    if (count > SkinExtras.maxStickers) throw const FormatException();
    final stickers = <SkinSticker>[];
    for (var i = 0; i < count; i++) {
      final kind = StickerKind.values[byte()];
      final u = _unpack(wide(), -0.5, 1.5), v = _unpack(wide(), -0.5, 2.5);
      final size = _unpack(
        wide(),
        0,
        1,
      ).clamp(SkinSticker.minSize, SkinSticker.maxSize);
      final angle = _unpack(wide(), 0, 2 * math.pi);
      final flags = byte();
      stickers.add(
        SkinSticker(
          kind,
          u: u,
          v: v,
          size: size,
          angle: angle,
          flip: flags & 1 != 0,
          outline: flags & 2 != 0,
          font: StickerFont.values[flags >> 2],
          color: color(),
          text: kind == StickerKind.text ? text(maxSticker) : '',
        ),
      );
    }
    SkinArt? art;
    if (has & 4 != 0) {
      final colors = byte();
      if (colors > SkinArt.maxColors) throw const FormatException();
      final palette = [for (var i = 0; i < colors; i++) color()];
      final cells = Uint8List(SkinArt.columns * SkinArt.rows);
      var i = 0;
      void put(int c) {
        if (c > colors) throw const FormatException();
        if (i < cells.length) cells[i++] = c;
      }

      final short = byte() == 1;
      while (i < cells.length) {
        final b = byte();
        if (short) {
          for (var n = b >> 4; n >= 0; n--) {
            put(b & 15);
          }
        } else {
          put(b >> 4);
          put(b & 15);
        }
      }
      art = SkinArt(cells, palette);
    }
    return SkinExtras(
      buttons: buttons,
      dpad: dpad,
      scale: scale,
      turn: turn,
      strength: strength,
      light: light,
      cabinet: cabinet,
      stickers: stickers,
      art: art,
    );
  }

  /// One short line without characters that change how others are shown.
  static String clean(String s, int max) {
    final t = s
        .replaceAll(
          RegExp(
            r'[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]',
          ),
          '',
        )
        .trim();
    return String.fromCharCodes(t.runes.take(max)).trim();
  }
}
