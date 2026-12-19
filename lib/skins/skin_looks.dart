import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../models/models.dart';
import 'retro_skins.dart';
import 'skin_decor.dart';
import 'skin_paint.dart';

/// A set of colours, finish and pattern that go well together.
class SkinLook {
  const SkinLook(
    this.name,
    this.finish,
    this.pattern, {
    required this.shell,
    required this.shell2,
    required this.dpad,
    required this.button,
    required this.ink,
    required this.bezel,
    required this.pill,
    this.second,
    this.buttons = ButtonShape.round,
    this.pad = DpadShape.cross,
    this.light,
    this.scale = 1,
    this.turn = 0,
    this.stickers = const [],
  });

  final String name;
  final SkinFinish finish;
  final SkinPattern pattern;
  final int shell, shell2, dpad, button, ink, bezel, pill;

  /// Every other button.
  final int? second;

  final ButtonShape buttons;
  final DpadShape pad;
  final int? light;
  final double scale;
  final int turn;

  /// Only on a skin that has none of its own.
  final List<SkinSticker> stickers;

  static SkinLook named(String name) => all.firstWhere((l) => l.name == name);

  /// [skin] with this look. [turn] moves every colour around the wheel.
  RetroSkin on(
    RetroSkin skin, {
    double turn = 0,
    SkinFinish? finish,
    SkinPattern? pattern,
  }) {
    Color c(int v) {
      final color = Color(0xFF000000 | v);
      if (turn == 0) return color;
      final hsv = HSVColor.fromColor(color);
      return hsv.withHue((hsv.hue + turn) % 360).toColor();
    }

    final faces = skin.system.faceButtons;
    final x = skin.extras;
    final own = !all.any((l) => identical(l.stickers, x.stickers));
    return legible(
      skin.remade(
        finish: finish ?? this.finish,
        pattern: pattern ?? this.pattern,
        shell: c(shell),
        shell2: c(shell2),
        dpad: c(dpad),
        button: c(button),
        buttons: {
          if (second case final v?)
            for (var i = 0; i < faces.length; i += 2) faces[i]: c(v),
          if (skin.system == GameSystem.n64) PadButton.cUp: c(second ?? pill),
        },
        ink: c(ink),
        bezel: c(bezel),
        pill: c(pill),
        extras: SkinExtras(
          buttons: buttons,
          dpad: pad,
          scale: scale,
          turn: this.turn,
          light: light == null ? null : c(light!),
          stickers: own ? x.stickers : stickers,
          art: x.art,
        ),
      ),
    );
  }

  static RetroSkin surprise(RetroSkin skin, math.Random random) {
    T any<T>(List<T> of) => of[random.nextInt(of.length)];
    final look = any(all);
    final next = look.on(
      skin,
      turn: random.nextInt(12) * 30.0,
      finish: random.nextBool() ? null : any(SkinFinish.values),
      pattern: random.nextBool() ? null : any(SkinPattern.values),
    );
    return next.remade(
      extras: next.extras.copy(
        buttons: random.nextInt(3) == 0 ? any(ButtonShape.values) : null,
        dpad: random.nextInt(3) == 0 ? any(DpadShape.values) : null,
        scale: 0.7 + random.nextInt(9) / 10,
        turn: random.nextBool() ? 0 : random.nextInt(8) * 45,
        light: random.nextInt(3) == 0 ? (next.button,) : null,
      ),
    );
  }

  static RetroSkin legible(RetroSkin s) =>
      s.remade(ink: readable(s.ink, s.paper));

  /// [ink], or a colour close to [on] that can be read there.
  static Color readable(Color ink, Color on) {
    final a = ink.computeLuminance(), b = on.computeLuminance();
    final contrast = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
    if (contrast >= 2) return ink;
    return Color.lerp(
      on.withValues(alpha: 1),
      b > 0.35 ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      0.7,
    )!;
  }

  /// A second colour that shows on [shell].
  static Color partner(Color shell, Color second) {
    final a = HSVColor.fromColor(shell), b = HSVColor.fromColor(second);
    final turn = (a.hue - b.hue).abs();
    final apart =
        (a.value - b.value).abs() +
        (a.saturation - b.saturation).abs() +
        math.min(turn, 360 - turn) / 90 * math.min(a.saturation, b.saturation);
    if (apart > 0.3) return second;
    return HSVColor.fromAHSV(
      1,
      (a.hue + 32) % 360,
      (a.saturation + 0.15).clamp(0.0, 1.0),
      a.value > 0.55 ? a.value - 0.32 : a.value + 0.36,
    ).toColor();
  }

  static const all = [
    SkinLook(
      'Night Drive',
      SkinFinish.gloss,
      SkinPattern.grid,
      shell: 0x1B1436,
      shell2: 0xFF4FA3,
      dpad: 0x0C0A1A,
      button: 0x35D6FF,
      second: 0xFF4FA3,
      ink: 0xFF9AD0,
      bezel: 0x0A0818,
      pill: 0x6A4BFF,
      light: 0xFF4FA3,
    ),
    SkinLook(
      'Stargazer',
      SkinFinish.gloss,
      SkinPattern.stars,
      shell: 0x2B2F8F,
      shell2: 0x8FA0FF,
      dpad: 0x12143F,
      button: 0xFFC72E,
      second: 0xFF8F5A,
      ink: 0xDCE2FF,
      bezel: 0x0E1036,
      pill: 0x6C7BFF,
      buttons: ButtonShape.star,
      pad: DpadShape.soft,
      stickers: [
        SkinSticker(
          StickerKind.planet,
          u: 0.13,
          v: 1.9,
          size: 0.17,
          angle: -0.2,
          color: Color(0xFFFF7AB8),
        ),
        SkinSticker(
          StickerKind.moon,
          u: 0.91,
          v: 1.9,
          size: 0.12,
          angle: -0.3,
          color: Color(0xFFFFE28A),
        ),
      ],
    ),
    SkinLook(
      'Blossom',
      SkinFinish.pearl,
      SkinPattern.waves,
      shell: 0xF6C3D2,
      shell2: 0xF07FA6,
      dpad: 0x6B2F48,
      button: 0xD9446F,
      ink: 0x8A2F52,
      bezel: 0x45202F,
      pill: 0x9C4A68,
    ),
    SkinLook(
      'Love Letter',
      SkinFinish.gloss,
      SkinPattern.dots,
      shell: 0xFFF1EC,
      shell2: 0xFFC2CF,
      dpad: 0x8E1F3F,
      button: 0xFF3D68,
      ink: 0xB02A50,
      bezel: 0x5A1229,
      pill: 0xB02A50,
      buttons: ButtonShape.heart,
      pad: DpadShape.petals,
      stickers: [
        SkinSticker(
          StickerKind.heart,
          u: 0.1,
          v: 1.9,
          size: 0.13,
          angle: -0.3,
          color: Color(0xFFFF4D7D),
        ),
        SkinSticker(
          StickerKind.heart,
          u: 0.2,
          v: 1.94,
          size: 0.08,
          angle: 0.25,
          color: Color(0xFFFF9DB5),
        ),
      ],
    ),
    SkinLook(
      'Boardwalk',
      SkinFinish.gloss,
      SkinPattern.fade,
      shell: 0x19C3C9,
      shell2: 0xFF6FB0,
      dpad: 0x10394A,
      button: 0xFFE45C,
      ink: 0x0B3140,
      bezel: 0x0E2C3A,
      pill: 0x10394A,
    ),
    SkinLook(
      'Racer',
      SkinFinish.gloss,
      SkinPattern.racing,
      shell: 0xF4F1E8,
      shell2: 0xD8322E,
      dpad: 0x202024,
      button: 0x1F3C9C,
      ink: 0x1F2A5C,
      bezel: 0x1D1D22,
      pill: 0x3A3A42,
    ),
    SkinLook(
      'Pit Lane',
      SkinFinish.carbon,
      SkinPattern.racing,
      shell: 0x3A3D44,
      shell2: 0xC4202B,
      dpad: 0x101114,
      button: 0x17181C,
      ink: 0xF2F2F2,
      bezel: 0x0B0B0D,
      pill: 0xC4202B,
      buttons: ButtonShape.hexagon,
      pad: DpadShape.keys,
      light: 0xFF3B30,
    ),
    SkinLook(
      'Last Light',
      SkinFinish.matte,
      SkinPattern.sunset,
      shell: 0x3B1A5A,
      shell2: 0xFF6E4A,
      dpad: 0x1E0C30,
      button: 0xFFC24B,
      ink: 0xFFC9A3,
      bezel: 0x180A26,
      pill: 0x8A3FA8,
    ),
    SkinLook(
      'Comic',
      SkinFinish.matte,
      SkinPattern.halftone,
      shell: 0xFFD23E,
      shell2: 0xFF7A1F,
      dpad: 0x1C1C20,
      button: 0x2F6BFF,
      second: 0xE5343D,
      ink: 0x1C1C20,
      bezel: 0x1C1C20,
      pill: 0x1C1C20,
    ),
    SkinLook(
      'Mainframe',
      SkinFinish.matte,
      SkinPattern.circuit,
      shell: 0x0B2B22,
      shell2: 0x2BD98A,
      dpad: 0x05140F,
      button: 0x0F3D30,
      ink: 0x8CF7C4,
      bezel: 0x04100C,
      pill: 0x1E7A58,
      buttons: ButtonShape.octagon,
      pad: DpadShape.disc,
      light: 0x3BFFA5,
    ),
    SkinLook(
      'Galaxy',
      SkinFinish.glitter,
      SkinPattern.stars,
      shell: 0x231A5C,
      shell2: 0xC9B8FF,
      dpad: 0x0D0A24,
      button: 0xFF77C8,
      second: 0x8FD3FF,
      ink: 0xE4DBFF,
      bezel: 0x0D0A24,
      pill: 0x7C6BE0,
    ),
    SkinLook(
      'Chrome',
      SkinFinish.metal,
      SkinPattern.plain,
      shell: 0xB9BFC8,
      shell2: 0x6F7783,
      dpad: 0x23262B,
      button: 0xFF5A36,
      ink: 0x23262B,
      bezel: 0x17191D,
      pill: 0x4A505A,
    ),
    SkinLook(
      'Prism',
      SkinFinish.hologram,
      SkinPattern.plain,
      shell: 0xDDE3F2,
      shell2: 0xA6B4E8,
      dpad: 0x3D3A66,
      button: 0xFFFFFF,
      ink: 0x3D3A66,
      bezel: 0x22203F,
      pill: 0x7C78B8,
      buttons: ButtonShape.diamond,
      pad: DpadShape.soft,
    ),
    SkinLook(
      'Cabin',
      SkinFinish.wood,
      SkinPattern.plain,
      shell: 0xB9763F,
      shell2: 0x6E4327,
      dpad: 0x2B1A10,
      button: 0xF0E2C4,
      second: 0xC8452E,
      ink: 0x2B1A10,
      bezel: 0x21140C,
      pill: 0x4A2E1B,
      buttons: ButtonShape.square,
    ),
    SkinLook(
      'Ice Pop',
      SkinFinish.clear,
      SkinPattern.fade,
      shell: 0x8FDDF2,
      shell2: 0xF59BDA,
      dpad: 0x2B4A62,
      button: 0xFFFFFF,
      ink: 0x163447,
      bezel: 0x1A2F3E,
      pill: 0x2B4A62,
    ),
    SkinLook(
      'Two-Tone',
      SkinFinish.gloss,
      SkinPattern.checkers,
      shell: 0xF5F5F2,
      shell2: 0x1B1B1F,
      dpad: 0xE5343D,
      button: 0xE5343D,
      ink: 0xC01F28,
      bezel: 0x17171A,
      pill: 0xE5343D,
    ),
    SkinLook(
      'Paintball',
      SkinFinish.gloss,
      SkinPattern.splash,
      shell: 0xF7F7F5,
      shell2: 0x7A3DF0,
      dpad: 0x202026,
      button: 0xFF5A1F,
      second: 0x12B886,
      ink: 0x202026,
      bezel: 0x17171C,
      pill: 0x7A3DF0,
      buttons: ButtonShape.flower,
    ),
    SkinLook(
      'Lagoon',
      SkinFinish.matte,
      SkinPattern.waves,
      shell: 0x0B3D5C,
      shell2: 0x1FB5A8,
      dpad: 0x06202F,
      button: 0xF6C945,
      ink: 0xA9F0E6,
      bezel: 0x061C2A,
      pill: 0x06202F,
    ),
    SkinLook(
      'Trail',
      SkinFinish.matte,
      SkinPattern.camo,
      shell: 0x8A9460,
      shell2: 0x566038,
      dpad: 0x22271A,
      button: 0xE0B84A,
      ink: 0x1F2415,
      bezel: 0x1A1E13,
      pill: 0x22271A,
    ),
    SkinLook(
      'Ember',
      SkinFinish.gloss,
      SkinPattern.rays,
      shell: 0x2A1216,
      shell2: 0x8E2417,
      dpad: 0x0D090A,
      button: 0xFF8A3D,
      ink: 0xFFB98C,
      bezel: 0x120809,
      pill: 0xFFB347,
    ),
    SkinLook(
      'Sorbet',
      SkinFinish.matte,
      SkinPattern.split,
      shell: 0xBFEBD6,
      shell2: 0xFFB7A0,
      dpad: 0x35594B,
      button: 0xF2624F,
      ink: 0x2B4A3E,
      bezel: 0x24382F,
      pill: 0x35594B,
    ),
    SkinLook(
      'Treasure',
      SkinFinish.metal,
      SkinPattern.plain,
      shell: 0xD9A93A,
      shell2: 0x8A5A16,
      dpad: 0x3A2A10,
      button: 0x8A1F28,
      ink: 0x3A2A10,
      bezel: 0x241A0A,
      pill: 0x3A2A10,
    ),
    SkinLook(
      'Lilac Fog',
      SkinFinish.pearl,
      SkinPattern.plain,
      shell: 0xCDBDF2,
      shell2: 0x8F78D8,
      dpad: 0x4A3D73,
      button: 0x7C5CE0,
      ink: 0x4A3D73,
      bezel: 0x2A2244,
      pill: 0x6A58A0,
    ),
  ];
}
