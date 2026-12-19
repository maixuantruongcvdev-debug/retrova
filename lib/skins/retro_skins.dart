import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../ui/game/controller_pad.dart';
import 'skin_code.dart';
import 'skin_decor.dart';
import 'skin_paint.dart';

/// The order is part of shared links: add new ones at the end.
enum RetroFamily { pocket, color, advance, flip, nes, snes, genesis, n64, ds }

class RetroSkin {
  const RetroSkin({
    required this.id,
    required this.name,
    required this.family,
    required this.shell,
    required this.dpad,
    required this.button,
    required this.ink,
    this.buttons = const {},
    this.clear = false,
    this.bezel = const Color(0xFF2A2A30),
    this.pill = const Color(0xFF8C8A84),
  }) : finish = null,
       pattern = SkinPattern.plain,
       shell2 = shell,
       text = 'Retrova',
       extras = const SkinExtras(),
       changedAt = null;

  /// Made in Skin Studio.
  RetroSkin.made({
    required this.id,
    required this.name,
    required this.family,
    required SkinFinish this.finish,
    required this.pattern,
    required Color shell,
    required this.shell2,
    required this.dpad,
    required this.button,
    required this.ink,
    required this.bezel,
    required this.pill,
    this.buttons = const {},
    this.text = 'Retrova',
    this.extras = const SkinExtras(),
    this.changedAt,
  }) : clear = finish == SkinFinish.clear,
       shell = shell.withValues(alpha: finish == SkinFinish.clear ? 0.8 : 1);

  final String id;
  final String name;
  final RetroFamily family;

  final Color shell;
  final Color dpad;
  final Color button;

  final Map<PadButton, Color> buttons;

  final Color ink;
  final bool clear;
  final Color bezel;

  final Color pill;

  /// Null for the skins that come with Retrova.
  final SkinFinish? finish;
  final SkinPattern pattern;

  /// The colour of the [pattern].
  final Color shell2;

  /// Printed under the screen.
  final String text;

  final SkinExtras extras;

  final DateTime? changedAt;

  bool get made => finish != null;

  /// The same skin with changes, as one made in Skin Studio.
  RetroSkin remade({
    String? id,
    String? name,
    SkinFinish? finish,
    SkinPattern? pattern,
    Color? shell,
    Color? shell2,
    Color? dpad,
    Color? button,
    Color? ink,
    Color? bezel,
    Color? pill,
    Map<PadButton, Color>? buttons,
    String? text,
    SkinExtras? extras,
    DateTime? changedAt,
  }) => RetroSkin.made(
    id: id ?? this.id,
    name: name ?? this.name,
    family: family,
    finish:
        finish ?? this.finish ?? (clear ? SkinFinish.clear : SkinFinish.matte),
    pattern: pattern ?? this.pattern,
    shell: shell ?? this.shell,
    shell2: shell2 ?? this.shell2,
    dpad: dpad ?? this.dpad,
    button: button ?? this.button,
    ink: (ink ?? this.ink).withValues(alpha: 1),
    bezel: bezel ?? this.bezel,
    pill: pill ?? this.pill,
    buttons: buttons ?? this.buttons,
    text: text ?? this.text,
    extras: extras ?? this.extras,
    changedAt: changedAt ?? this.changedAt,
  );

  static RetroSkin? fromJson(Map<String, dynamic> j) {
    final skin = SkinCode.decode('${j['code']}', id: '${j['id']}');
    return skin?.remade(changedAt: DateTime.tryParse('${j['changedAt']}'));
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': SkinCode.encode(this),
    'changedAt': (changedAt ?? DateTime(2026)).toIso8601String(),
  };

  String get author => made ? 'you' : 'Retrova';

  /// A skin made in Skin Studio travels inside its link.
  Uri get link => Uri(
    scheme: 'retrova',
    host: 'skin',
    path: '/${made ? SkinCode.encode(this) : id}',
  );

  /// What [ink] is mostly printed on.
  Color get paper => family == RetroFamily.nes ? bezel : shell;

  /// Wells and dishes let pattern and finish shine through.
  Color get _well =>
      made ? Colors.black.withValues(alpha: 0.15) : _shade(shell, -0.07);

  Color colorOf(PadButton b) => buttons[b] ?? button;

  /// Of the shoulder buttons, unless they have one of their own.
  Color get shoulder => family == RetroFamily.n64
      ? _shade(shell, 0.12)
      : _shade(shell, shell.computeLuminance() > 0.4 ? -0.12 : 0.14);

  GameSystem get system => switch (family) {
    RetroFamily.pocket || RetroFamily.color => GameSystem.gbc,
    RetroFamily.advance || RetroFamily.flip => GameSystem.gba,
    RetroFamily.nes => GameSystem.nes,
    RetroFamily.snes => GameSystem.snes,
    RetroFamily.genesis => GameSystem.genesis,
    RetroFamily.n64 => GameSystem.n64,
    RetroFamily.ds => GameSystem.nds,
  };

  String get era => switch (family) {
    RetroFamily.pocket => 'Game Boy',
    RetroFamily.color => 'Game Boy Color',
    RetroFamily.advance => 'Advance',
    RetroFamily.flip => 'Advance SP',
    RetroFamily.nes => 'NES',
    RetroFamily.snes => 'SNES',
    RetroFamily.genesis => 'Genesis',
    RetroFamily.n64 => 'N64',
    RetroFamily.ds => 'DS',
  };

  bool get handheld => switch (family) {
    RetroFamily.pocket ||
    RetroFamily.color ||
    RetroFamily.advance ||
    RetroFamily.flip ||
    RetroFamily.ds => true,
    _ => false,
  };

  bool get lettersOn => switch (family) {
    RetroFamily.pocket || RetroFamily.color || RetroFamily.nes => false,
    _ => true,
  };

  bool get tv => !handheld;

  /// Shows [text]. On a TV skin it is on the TV.
  bool get hasText => family != RetroFamily.ds;

  EdgeInsets get screenInsets => switch (family) {
    RetroFamily.pocket ||
    RetroFamily.color => const EdgeInsets.fromLTRB(42, 40, 42, 22),
    _ when tv => const EdgeInsets.fromLTRB(30, 26, 30, 96),
    _ => const EdgeInsets.fromLTRB(22, 22, 22, 18),
  };

  String get defaultFilter => switch (family) {
    RetroFamily.pocket => 'Original Game Boy',
    RetroFamily.color ||
    RetroFamily.advance ||
    RetroFamily.flip ||
    RetroFamily.ds => 'Handheld LCD',
    _ => 'CRT',
  };

  /// The skins made on this device. The store fills it.
  static final List<RetroSkin> mine = [];

  static RetroSkin? byId(String id) {
    final key = id.toLowerCase();
    return all.where((s) => s.id == key).firstOrNull ??
        mine.where((s) => s.id == key).firstOrNull;
  }

  static const madePrefix = 'my-';

  /// [id], unless it is a skin that was made here and is gone.
  static String? known(String? id) =>
      id != null && id.startsWith(madePrefix) && byId(id) == null ? null : id;

  static RetroSkin classicFor(GameSystem system) =>
      all.firstWhere((s) => s.system == system);

  static List<RetroSkin> forSystem(GameSystem system) => [
    for (final s in mine.reversed)
      if (s.system == system) s,
    ...builtIn(system),
  ];

  static List<RetroSkin> builtIn(GameSystem system) =>
      all.where((s) => s.system == system).toList();

  static const all = [
    RetroSkin(
      id: 'pocket-classic',
      name: 'Pocket Classic',
      family: RetroFamily.pocket,
      shell: Color(0xFFC6C2B6),
      dpad: Color(0xFF1E1E22),
      button: Color(0xFF8F1E50),
      ink: Color(0xFF2B2D63),
      bezel: Color(0xFF5D5F6B),
    ),
    RetroSkin(
      id: 'slim-silver',
      name: 'Slim Silver',
      family: RetroFamily.pocket,
      shell: Color(0xFFB9BCC2),
      dpad: Color(0xFF2A2A2E),
      button: Color(0xFF3A3A3F),
      ink: Color(0xFF2B2D63),
      bezel: Color(0xFF4E5058),
      pill: Color(0xFF7E8088),
    ),
    RetroSkin(
      id: 'pocket-gold',
      name: 'Pocket Gold',
      family: RetroFamily.pocket,
      shell: Color(0xFFCDB46A),
      dpad: Color(0xFF2A2A2E),
      button: Color(0xFF3A3A3F),
      ink: Color(0xFF4A3A10),
      bezel: Color(0xFF5A5648),
      pill: Color(0xFF8C7E50),
    ),
    RetroSkin(
      id: 'clear-pocket',
      name: 'Clear Pocket',
      family: RetroFamily.pocket,
      shell: Color(0xC7D6DADE),
      dpad: Color(0xFF2A2A2E),
      button: Color(0xFF5A5E66),
      ink: Color(0xFF2B2D63),
      bezel: Color(0xFF4E5058),
      clear: true,
    ),
    RetroSkin(
      id: 'atomic-clear',
      name: 'Atomic Clear',
      family: RetroFamily.color,
      shell: Color(0xD96C54AA),
      dpad: Color(0xFF2B2340),
      button: Color(0xFF3B2F5E),
      ink: Color(0xFFE8E2FF),
      pill: Color(0xFF3B2F5E),
      clear: true,
    ),
    RetroSkin(
      id: 'teal',
      name: 'Teal',
      family: RetroFamily.color,
      shell: Color(0xFF1FA7A8),
      dpad: Color(0xFF1D2A2E),
      button: Color(0xFF263B3F),
      ink: Color(0xFF0E3B3C),
      pill: Color(0xFF263B3F),
    ),
    RetroSkin(
      id: 'berry',
      name: 'Berry',
      family: RetroFamily.color,
      shell: Color(0xFFC2275D),
      dpad: Color(0xFF2A1A22),
      button: Color(0xFF3A2430),
      ink: Color(0xFFF7C6D8),
      pill: Color(0xFF3A2430),
    ),
    RetroSkin(
      id: 'kiwi',
      name: 'Kiwi',
      family: RetroFamily.color,
      shell: Color(0xFF9CC53A),
      dpad: Color(0xFF223018),
      button: Color(0xFF2D3A22),
      ink: Color(0xFF2D3A22),
      pill: Color(0xFF2D3A22),
    ),
    RetroSkin(
      id: 'dandelion',
      name: 'Dandelion',
      family: RetroFamily.color,
      shell: Color(0xFFF2C230),
      dpad: Color(0xFF3A3018),
      button: Color(0xFF4A3E22),
      ink: Color(0xFF4A3E22),
      pill: Color(0xFF4A3E22),
    ),
    RetroSkin(
      id: 'indigo',
      name: 'Indigo',
      family: RetroFamily.advance,
      shell: Color(0xFF4D3FAE),
      dpad: Color(0xFF2B235F),
      button: Color(0xFFA9A0E6),
      ink: Color(0xB3FFFFFF),
      bezel: Color(0xFF1B1640),
      pill: Color(0xFF2B235F),
    ),
    RetroSkin(
      id: 'glacier',
      name: 'Glacier',
      family: RetroFamily.advance,
      shell: Color(0xC796BEE6),
      dpad: Color(0xFF3A4A66),
      button: Color(0xFFDDE6F2),
      ink: Color(0xFF24324A),
      bezel: Color(0xFF1E2636),
      pill: Color(0xFF3A4A66),
      clear: true,
    ),
    RetroSkin(
      id: 'spice',
      name: 'Spice',
      family: RetroFamily.advance,
      shell: Color(0xFFE8762B),
      dpad: Color(0xFF3A2418),
      button: Color(0xFF3A2418),
      ink: Color(0xFF3A2418),
      bezel: Color(0xFF2A1A12),
      pill: Color(0xFF3A2418),
    ),
    RetroSkin(
      id: 'platinum-flip',
      name: 'Platinum Flip',
      family: RetroFamily.flip,
      shell: Color(0xFFC9CDD3),
      dpad: Color(0xFF3A3D44),
      button: Color(0xFF8D929B),
      ink: Color(0xFF3A3D44),
      bezel: Color(0xFF2A2C30),
      pill: Color(0xFF8D929B),
    ),
    RetroSkin(
      id: '8-bit-classic',
      name: '8-bit Classic',
      family: RetroFamily.nes,
      shell: Color(0xFFC9C8C2),
      dpad: Color(0xFF111111),
      button: Color(0xFFC8202A),
      ink: Color(0xFFC8202A),
      bezel: Color(0xFF111111),
      pill: Color(0xFF111111),
    ),
    RetroSkin(
      id: 'red-gold',
      name: 'Red & Gold',
      family: RetroFamily.nes,
      shell: Color(0xFF8A1C22),
      dpad: Color(0xFF111111),
      button: Color(0xFFC8202A),
      ink: Color(0xFFE3C46A),
      bezel: Color(0xFF111111),
      pill: Color(0xFF111111),
    ),
    RetroSkin(
      id: '16-bit-color',
      name: '16-bit Color',
      family: RetroFamily.snes,
      shell: Color(0xFFD3D2DA),
      dpad: Color(0xFF3B3B42),
      button: Color(0xFFD8383B),
      buttons: {
        PadButton.a: Color(0xFFD8383B),
        PadButton.b: Color(0xFFE8C33A),
        PadButton.x: Color(0xFF3E57C4),
        PadButton.y: Color(0xFF2F9A4C),
      },
      ink: Color(0xFF6A6A74),
      pill: Color(0xFF8E8D96),
    ),
    RetroSkin(
      id: '16-bit-lavender',
      name: '16-bit Lavender',
      family: RetroFamily.snes,
      shell: Color(0xFFCFCED6),
      dpad: Color(0xFF3B3B42),
      button: Color(0xFF5A4A9A),
      buttons: {PadButton.x: Color(0xFFA79CD8), PadButton.y: Color(0xFFA79CD8)},
      ink: Color(0xFF5A4A9A),
      pill: Color(0xFF8E8D96),
    ),
    RetroSkin(
      id: 'mega-black',
      name: 'Mega Black',
      family: RetroFamily.genesis,
      shell: Color(0xFF19191B),
      dpad: Color(0xFF3A3A40),
      button: Color(0xFF0F0F10),
      ink: Color(0xFF9A9AA0),
      pill: Color(0xFF2A2A2E),
    ),
    RetroSkin(
      id: 'arcade-red',
      name: 'Arcade Red',
      family: RetroFamily.genesis,
      shell: Color(0xFF19191B),
      dpad: Color(0xFF3A3A40),
      button: Color(0xFFC8202A),
      ink: Color(0xFFC8202A),
      pill: Color(0xFF2A2A2E),
    ),
    RetroSkin(
      id: 'charcoal',
      name: 'Charcoal',
      family: RetroFamily.n64,
      shell: Color(0xFF4A4A50),
      dpad: Color(0xFF2A2A2E),
      button: Color(0xFF2E5BD8),
      buttons: {PadButton.b: Color(0xFF20A04A), PadButton.z: Color(0xFF2A2A2E)},
      ink: Color(0xFFA0A0A8),
      pill: Color(0xFFC8202A),
    ),
    RetroSkin(
      id: 'jungle-clear',
      name: 'Jungle Clear',
      family: RetroFamily.n64,
      shell: Color(0xD9288C5A),
      dpad: Color(0xFF1E3A2A),
      button: Color(0xFF2E5BD8),
      buttons: {PadButton.b: Color(0xFF20A04A), PadButton.z: Color(0xFF1E3A2A)},
      ink: Color(0xFFD8F2E2),
      pill: Color(0xFFC8202A),
      clear: true,
    ),
    RetroSkin(
      id: 'atomic-clear-64',
      name: 'Atomic Clear 64',
      family: RetroFamily.n64,
      shell: Color(0xE06E50AA),
      dpad: Color(0xFF2B2340),
      button: Color(0xFF2E5BD8),
      buttons: {PadButton.b: Color(0xFF20A04A), PadButton.z: Color(0xFF2B2340)},
      ink: Color(0xFFE8E2FF),
      pill: Color(0xFFC8202A),
      clear: true,
    ),
    RetroSkin(
      id: 'phat-silver',
      name: 'Phat Silver',
      family: RetroFamily.ds,
      shell: Color(0xFFC8CBD0),
      dpad: Color(0xFF3A3D44),
      button: Color(0xFF5A5E66),
      ink: Color(0xFF3A3D44),
      bezel: Color(0xFF2A2C30),
      pill: Color(0xFF5A5E66),
    ),
    RetroSkin(
      id: 'lite-white',
      name: 'Lite White',
      family: RetroFamily.ds,
      shell: Color(0xFFF2F2F2),
      dpad: Color(0xFF2A2A2E),
      button: Color(0xFFDADADA),
      ink: Color(0xFF8A8A90),
      bezel: Color(0xFF1C1C1E),
      pill: Color(0xFFBDBDC2),
    ),
  ];
}

String skinIdFor(OrbitSettings settings, Game game) =>
    RetroSkin.known(game.skinId) ?? systemSkinId(settings, game.system);

String systemSkinId(OrbitSettings settings, GameSystem system) =>
    RetroSkin.known(settings.systemSkins[system.name]) ??
    RetroSkin.classicFor(system).id;

Color _shade(Color c, double t) =>
    t < 0 ? Color.lerp(c, Colors.black, -t)! : Color.lerp(c, Colors.white, t)!;

void _text(
  Canvas canvas,
  String s,
  Offset center,
  double size,
  Color color, {
  double spacing = 0,
  bool italic = false,
  FontWeight weight = FontWeight.w700,
  double angle = 0,
  double? maxWidth,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        letterSpacing: spacing,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas.save();
  canvas.translate(center.dx, center.dy);
  if (angle != 0) canvas.rotate(angle);
  if (maxWidth != null && tp.width > maxWidth) {
    canvas.scale(maxWidth / tp.width);
  }
  tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  canvas.restore();
}

void _orbitMark(Canvas canvas, Offset c, double size, Color color) {
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = size * 0.09
    ..color = color;
  canvas.drawCircle(c, size * 0.18, p);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(-0.28);
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: size, height: size * 0.36),
    p,
  );
  canvas.restore();
}

class RetroShellPainter extends CustomPainter {
  RetroShellPainter({
    required this.skin,
    this.screen,
    this.landscape = false,
    this.deckTop,
  });

  final RetroSkin skin;

  final double? deckTop;

  final Rect? screen;
  final bool landscape;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final s = screen;
    final deck = deckTop;
    if (skin.tv && !landscape && s != null && deck != null) {
      _television(canvas, size, s, deck);
      return;
    }
    paintPlastic(canvas, r, skin);
    final art = skin.extras.art, stickers = skin.extras.stickers;
    final map = s == null || art == null && stickers.isEmpty
        ? null
        : landscape
        ? SkinMap.sideways(size, left: s.left, right: size.width - s.right)
        : SkinMap(size, padTop: deck ?? size.height * 0.54);
    if (map != null && art != null) map.paintArt(canvas, art);
    if (map != null && landscape) map.paintStickers(canvas, stickers);
    if (s != null) _bezel(canvas, s);
    if (!landscape && s != null) _wordmark(canvas, s);
    _speaker(canvas, size);
    if (map != null && !landscape) map.paintStickers(canvas, stickers);
  }

  /// What was painted last. The body takes far longer to draw than anything
  /// else, and stays the same while a sticker or a button moves.
  static final _plastic = <Object, ui.Picture>{};

  static void paintPlastic(Canvas canvas, Rect r, RetroSkin skin) {
    if (r.isEmpty) return;
    final x = skin.extras;
    final key = (
      r.size,
      skin.shell,
      skin.shell2,
      skin.pattern,
      skin.finish,
      skin.clear,
      (x.scale, x.turn, x.strength),
    );
    final picture = _plastic.remove(key) ?? _recordPlastic(r.size, skin);
    _plastic[key] = picture;
    if (_plastic.length > 48) _plastic.remove(_plastic.keys.first);
    canvas
      ..save()
      ..translate(r.left, r.top)
      ..drawPicture(picture)
      ..restore();
  }

  static ui.Picture _recordPlastic(Size size, RetroSkin skin) {
    final recorder = ui.PictureRecorder();
    _drawPlastic(Canvas(recorder), Offset.zero & size, skin);
    return recorder.endRecording();
  }

  static void _drawPlastic(Canvas canvas, Rect r, RetroSkin skin) {
    if (skin.clear) {
      canvas.drawRect(r, Paint()..color = const Color(0xFF1C2A22));
      final chip = Paint()..color = const Color(0xFF0E1410);
      final pin = Paint()..color = const Color(0xFF8A8F86);
      for (final (fx, fy, fw, fh) in [
        (0.58, 0.74, 0.22, 0.07),
        (0.16, 0.86, 0.14, 0.05),
        (0.66, 0.9, 0.12, 0.04),
      ]) {
        final c = Rect.fromLTWH(
          r.left + r.width * fx,
          r.top + r.height * fy,
          r.width * fw,
          r.height * fh,
        );
        canvas.drawRect(c, chip);
        for (var x = c.left + 3; x < c.right - 2; x += 6) {
          canvas.drawRect(Rect.fromLTWH(x, c.top - 3, 2, 3), pin);
          canvas.drawRect(Rect.fromLTWH(x, c.bottom, 2, 3), pin);
        }
      }
      final trace = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x553FBF6A);
      for (var i = 0; i < 6; i++) {
        final y = r.top + r.height * (0.7 + i * 0.045);
        canvas.drawPath(
          Path()
            ..moveTo(r.left, y)
            ..lineTo(r.left + r.width * 0.3, y)
            ..lineTo(r.left + r.width * 0.36, y - 14)
            ..lineTo(r.right, y - 14),
          trace,
        );
      }
    }
    canvas.drawRect(r, Paint()..color = skin.shell);
    paintPattern(
      canvas,
      r,
      skin.pattern,
      skin.shell2.withValues(
        alpha: skin.extras.strength * (skin.clear ? 0.72 : 1),
      ),
      scale: skin.extras.scale,
      turn: skin.extras.turn,
    );
    if (skin.clear) {
      final line = Paint()
        ..color = Colors.white.withValues(alpha: 0.05)
        ..strokeWidth = 2;
      for (var x = -r.height; x < r.width; x += 9) {
        canvas.drawLine(
          Offset(r.left + x, r.bottom),
          Offset(r.left + x + r.height, r.top),
          line,
        );
      }
    }
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          radius: 1.1,
          colors: [
            Colors.white.withValues(alpha: 0.06),
            Colors.black.withValues(alpha: 0.16),
          ],
        ).createShader(r),
    );
    final finish = skin.finish;
    if (finish != null) paintFinish(canvas, r, finish);
  }

  void _television(Canvas canvas, Size size, Rect s, double deckTop) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E0D0C),
    );
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.018);
    for (var x = 0.0; x < size.width; x += 22) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 11, deckTop), stripe);
    }
    final cabinet = skin.extras.cabinet;
    final body = Rect.fromLTRB(
      s.left - 22,
      s.top - 20,
      s.right + 22,
      s.bottom + 70,
    );
    final rr = RRect.fromRectAndRadius(body, const Radius.circular(28));
    canvas.drawRRect(
      rr.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cabinet == null
              ? const [Color(0xFF3A342D), Color(0xFF1F1B17)]
              : [_shade(cabinet, 0.08), _shade(cabinet, -0.3)],
        ).createShader(body),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(s.inflate(9), const Radius.circular(26)),
      Paint()..color = const Color(0xFF0A0908),
    );
    final y = s.bottom + 40;
    _text(
      canvas,
      skin.text.toUpperCase(),
      Offset(body.left + 57, y),
      12,
      cabinet != null && cabinet.computeLuminance() > 0.3
          ? const Color(0xFF26221E)
          : const Color(0xFFD8D2C4),
      spacing: 3,
      maxWidth: 92,
      italic: true,
      weight: FontWeight.w800,
    );
    final led = Offset(body.left + 114, y);
    final lit = skin.extras.light ?? const Color(0xFFFF4A3D);
    canvas.drawCircle(
      led,
      6,
      Paint()
        ..color = lit.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(led, 3, Paint()..color = lit);
    final slot = Paint()..color = const Color(0xFF14110F);
    final vents = math.max(body.center.dx - 44, led.dx + 14);
    for (var i = 0; i < 7 && vents + i * 13 + 6 < body.right - 92; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(vents + i * 13, y - 11, 6, 22),
          const Radius.circular(3),
        ),
        slot,
      );
    }
    for (final kx in [body.right - 72, body.right - 36]) {
      final k = Offset(kx, y);
      canvas.drawCircle(
        k.translate(0, 2),
        14,
        Paint()..color = Colors.black.withValues(alpha: 0.5),
      );
      canvas.drawCircle(
        k,
        14,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.4),
            colors: [Color(0xFF5A534B), Color(0xFF26221E)],
          ).createShader(Rect.fromCircle(center: k, radius: 14)),
      );
      final ridge = Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..strokeWidth = 1.2;
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(k + d * 10, k + d * 14, ridge);
      }
      canvas.drawLine(
        k,
        k + const Offset(0, -9),
        Paint()
          ..color = const Color(0xFFD8D2C4)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    final from = Offset(body.center.dx, body.bottom - 2);
    final to = Offset(size.width / 2, deckTop + 12);
    if (to.dy > from.dy) {
      final coil = Path()..moveTo(from.dx, from.dy);
      const steps = 36;
      final turns = math.max(2, ((to.dy - from.dy) / 8).round());
      for (var i = 1; i <= steps; i++) {
        final t = i / steps;
        final p = Offset.lerp(from, to, t) ?? to;
        coil.lineTo(p.dx + math.sin(t * turns * 2 * math.pi) * 6, p.dy);
      }
      canvas.drawPath(
        coil,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF3A3A3F),
      );
    }
    final pad = RRect.fromRectAndCorners(
      Rect.fromLTRB(8, deckTop + 10, size.width - 8, size.height - 6),
      topLeft: const Radius.circular(40),
      topRight: const Radius.circular(40),
      bottomLeft: const Radius.circular(46),
      bottomRight: const Radius.circular(46),
    );
    canvas.save();
    canvas.clipRRect(pad);
    paintPlastic(canvas, pad.outerRect, skin);
    // On the NES they go on top of the panel, which is drawn with the pad.
    if (skin.family != RetroFamily.nes) {
      final map = SkinMap(size, padTop: deckTop);
      if (skin.extras.art case final art?) map.paintArt(canvas, art);
      map.paintStickers(canvas, skin.extras.stickers);
    }
    canvas.restore();
    canvas.drawRRect(
      pad,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.18),
    );
  }

  void _bezel(Canvas canvas, Rect s) {
    final f = skin.family;
    final gb = f == RetroFamily.pocket || f == RetroFamily.color;
    final Rect b;
    final RRect rr;
    if (gb) {
      b = Rect.fromLTRB(s.left - 32, s.top - 28, s.right + 32, s.bottom + 18);
      rr = RRect.fromRectAndCorners(
        b,
        topLeft: const Radius.circular(10),
        topRight: const Radius.circular(10),
        bottomLeft: const Radius.circular(10),
        bottomRight: Radius.circular(landscape ? 18 : 44),
      );
    } else if (skin.handheld) {
      b = s.inflate(12);
      rr = RRect.fromRectAndRadius(b, const Radius.circular(14));
    } else {
      b = s.inflate(10);
      rr = RRect.fromRectAndRadius(b, const Radius.circular(16));
    }
    final bezel = skin.handheld ? skin.bezel : const Color(0xFF101012);
    canvas.drawRRect(
      rr.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    canvas.drawRRect(rr, Paint()..color = bezel);
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.35),
    );
    if (!skin.handheld) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(s.inflate(3), const Radius.circular(6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.08),
      );
    }
    if (gb) {
      final y = b.top + 14;
      _text(
        canvas,
        'RETROVA',
        Offset(b.center.dx, y),
        8.5,
        const Color(0xFFC9C9D2),
        spacing: 1.2,
      );
      const half = 30.0;
      canvas.drawRect(
        Rect.fromLTRB(b.left + 12, y - 1, b.center.dx - half - 8, y + 1),
        Paint()..color = const Color(0xFF8F1E50),
      );
      canvas.drawRect(
        Rect.fromLTRB(b.center.dx + half + 8, y - 1, b.right - 12, y + 1),
        Paint()..color = const Color(0xFF2B2D63),
      );
      final lamp = Offset(b.left + 16, s.top + s.height * 0.38);
      final lit = skin.extras.light ?? const Color(0xFFE3342F);
      canvas.drawCircle(
        lamp,
        7,
        Paint()
          ..color = lit.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(lamp, 4, Paint()..color = lit);
      _text(
        canvas,
        'POWER',
        lamp.translate(0, 14),
        6.5,
        const Color(0xFFC9C9D2),
        spacing: 0.6,
      );
    }
    if (f == RetroFamily.ds) {
      final p = Paint()..color = Colors.white.withValues(alpha: 0.18);
      canvas.drawCircle(Offset(b.left + 7, b.top + 7), 2, p);
      canvas.drawCircle(Offset(b.right - 7, b.top + 7), 2, p);
    }
  }

  void _wordmark(Canvas canvas, Rect s) {
    if (!skin.handheld || skin.family == RetroFamily.ds) return;
    final gb =
        skin.family == RetroFamily.pocket || skin.family == RetroFamily.color;
    final y = s.bottom + (gb ? 36 : 28);
    final tp = TextPainter(
      text: TextSpan(
        text: skin.text,
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          fontStyle: FontStyle.italic,
          color: skin.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(s.left - (gb ? 24 : 10), y - tp.height / 2));
  }

  void _speaker(Canvas canvas, Size size) {
    switch (skin.family) {
      case RetroFamily.pocket || RetroFamily.color when !landscape:
        final p = Paint()
          ..color = _shade(skin.shell, -0.14).withValues(alpha: 1)
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        final o = Offset(size.width - 100, size.height - 40);
        for (var i = 0; i < 5; i++) {
          final x = o.dx + i * 15.0;
          canvas.drawLine(Offset(x, o.dy), Offset(x + 30, o.dy - 52), p);
        }
      case RetroFamily.advance || RetroFamily.flip:
        final p = Paint()..color = _shade(skin.shell, -0.32);
        final o = landscape
            ? Offset(size.width - 54, size.height * 0.2)
            : Offset(size.width - 74, size.height - 56);
        for (var row = 0; row < 3; row++) {
          for (var col = 0; col < 3; col++) {
            canvas.drawCircle(
              o + Offset(col * 13.0 + row * 7.0, -row * 12.0),
              3.2,
              p,
            );
          }
        }
      default:
    }
  }

  @override
  bool shouldRepaint(covariant RetroShellPainter old) =>
      old.skin != skin ||
      old.screen != screen ||
      old.landscape != landscape ||
      old.deckTop != deckTop;
}

class CrtGlassPainter extends CustomPainter {
  const CrtGlassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.38)],
          stops: const [0.62, 1],
        ).createShader(r),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(0.2, 0.1),
          colors: [
            Colors.white.withValues(alpha: 0.09),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RetroBoot extends StatefulWidget {
  const RetroBoot({super.key, required this.skin, required this.onDone});
  final RetroSkin skin;
  final VoidCallback onDone;

  @override
  State<RetroBoot> createState() => _RetroBootState();
}

class _RetroBootState extends State<RetroBoot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.skin.tv ? 1100 : 1900),
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _BootPainter(widget.skin, _c.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _BootPainter extends CustomPainter {
  _BootPainter(this.skin, this.t);
  final RetroSkin skin;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (skin.tv) {
      if (t < 0.5) canvas.drawRect(r, Paint()..color = Colors.black);
      final white = Paint()..color = const Color(0xFFF2F6FF);
      if (t < 0.25) {
        final w = size.width * Curves.easeOut.transform(t / 0.25);
        canvas.drawRect(
          Rect.fromCenter(center: r.center, width: w, height: 2),
          white,
        );
      } else if (t < 0.5) {
        final h = math.max(2.0, size.height * ((t - 0.25) / 0.25));
        canvas.drawRect(
          Rect.fromCenter(center: r.center, width: size.width, height: h),
          white,
        );
      } else {
        final a = (1 - (t - 0.5) / 0.5).clamp(0.0, 1.0);
        canvas.drawRect(r, Paint()..color = white.color.withValues(alpha: a));
      }
      return;
    }
    final pocket = skin.family == RetroFamily.pocket;
    final fade = t < 0.85 ? 1.0 : (1 - (t - 0.85) / 0.15).clamp(0.0, 1.0);
    final bg = pocket ? const Color(0xFF9BBC0F) : const Color(0xFFF4F4EE);
    canvas.drawRect(r, Paint()..color = bg.withValues(alpha: fade));
    final drop = (t / 0.55).clamp(0.0, 1.0);
    final y = -size.height * 0.1 + size.height * 0.6 * drop;
    final ink = pocket ? const Color(0xFF0F380F) : const Color(0xFF5B3BFF);
    final tp = TextPainter(
      text: TextSpan(
        text: 'Retrova',
        style: TextStyle(
          fontSize: size.width * 0.13,
          fontWeight: FontWeight.w800,
          fontStyle: FontStyle.italic,
          color: ink.withValues(alpha: fade),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((size.width - tp.width) / 2, y - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _BootPainter old) => old.t != t;
}

class RetroPadPainter extends CustomPainter {
  RetroPadPainter({
    required this.skin,
    required this.zones,
    required this.pressed,
    required this.latched,
    required this.landscape,
    this.stick = Offset.zero,
    this.drawShell = false,
    this.depth,
  });

  final RetroSkin skin;

  final Map<PadButton, double>? depth;
  final List<PadZone> zones;
  final Set<PadButton> pressed;
  final Set<PadButton> latched;
  final bool landscape;
  final Offset stick;

  final bool drawShell;

  static const _dirs = {
    PadButton.up,
    PadButton.down,
    PadButton.left,
    PadButton.right,
  };

  bool _on(Set<PadButton> b) => _d(b) > 0.5;

  double _d(Set<PadButton> b) {
    if (b.isEmpty) return 0;
    if (b.every(latched.contains)) return 1;
    var v = 1.0;
    for (final x in b) {
      final dd = depth;
      v = math.min(
        v,
        dd == null ? (pressed.contains(x) ? 1.0 : 0.0) : (dd[x] ?? 0.0),
      );
    }
    return v;
  }

  bool _small = false;

  @override
  void paint(Canvas canvas, Size size) {
    _small = size.height < 200;
    if (drawShell) {
      RetroShellPainter.paintPlastic(canvas, Offset.zero & size, skin);
    }
    final arms = {
      for (final z in zones)
        if (z.label != 'diag' &&
            z.buttons.length == 1 &&
            _dirs.contains(z.buttons.first))
          z.buttons.first: z.rect,
    };
    final face = zones
        .where(
          (z) =>
              z.round &&
              z.label != 'AB' &&
              z.label != 'C' &&
              z.label != 'stick' &&
              z.buttons.length == 1,
        )
        .toList();
    if (skin.family == RetroFamily.nes && !landscape) {
      _nesPanel(canvas, size, arms, face);
    }
    if (drawShell && skin.family != RetroFamily.nes) _decor(canvas, size);
    if (arms.length == 4) _dpad(canvas, arms);
    _faceWell(canvas, face);
    for (final z in zones) {
      if (z.label == 'diag' || z.label == 'AB') continue;
      if (z.label == 'stick') {
        _stick(canvas, z);
      } else if (z.label == 'C') {
        _cButton(canvas, z);
      } else if (z.buttons.length == 1 && _dirs.contains(z.buttons.first)) {
        continue;
      } else if (z.round) {
        _button(canvas, z);
      } else if (z.buttons.contains(PadButton.menu)) {
        _menu(canvas, z);
      } else if (z.buttons.contains(PadButton.l) ||
          z.buttons.contains(PadButton.r) ||
          z.buttons.contains(PadButton.z)) {
        _shoulder(canvas, z);
      } else {
        _rubber(canvas, z);
      }
    }
  }

  void _decor(Canvas canvas, Size size) {
    final map = SkinMap(size, padTop: 0);
    final art = skin.extras.art;
    if (art == null && skin.extras.stickers.isEmpty) return;
    canvas.save();
    if (drawShell) {
      canvas.clipRect(Offset.zero & size);
    } else {
      // The body below the TV, as the shell painter draws it.
      canvas.clipRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(8, 10, size.width - 8, size.height - 6),
          topLeft: const Radius.circular(40),
          topRight: const Radius.circular(40),
          bottomLeft: const Radius.circular(46),
          bottomRight: const Radius.circular(46),
        ),
      );
    }
    if (art != null) map.paintArt(canvas, art);
    map.paintStickers(canvas, [
      for (final s in skin.extras.stickers)
        // Those beside the screen are out of sight here.
        if (s.v >= 1) s,
    ]);
    canvas.restore();
  }

  /// The lamp behind a button, brighter while it is held down.
  void _lamp(Canvas canvas, Path shape, double size, double down) {
    final light = skin.extras.light;
    if (light == null) return;
    canvas
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * (0.34 + 0.3 * down)
          ..color = light.withValues(alpha: 0.5 + 0.4 * down)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.2),
      )
      ..drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, size * 0.13)
          ..color = Color.lerp(light, Colors.white, 0.35 + 0.4 * down)!,
      );
  }

  void _nesPanel(
    Canvas canvas,
    Size size,
    Map<PadButton, Rect> arms,
    List<PadZone> face,
  ) {
    final up = arms[PadButton.up];
    if (up == null) return;
    final menu = zones
        .where((z) => z.buttons.contains(PadButton.menu))
        .firstOrNull;
    // Below the menu button, which sits on the light shell.
    final top = math.max(up.top - 26, (menu?.rect.bottom ?? 0) + 6);
    final panel = Rect.fromLTRB(
      12,
      top,
      size.width - 12,
      size.height - (_small ? 8 : 16),
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        panel,
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
        bottomLeft: Radius.circular(math.min(38, size.width * 0.1)),
        bottomRight: Radius.circular(math.min(38, size.width * 0.1)),
      ),
      Paint()..color = skin.made ? skin.bezel : const Color(0xFF1E1E1E),
    );
    _decor(canvas, size);
    // The three lines end above the button plates instead of running under.
    final plates = face.fold(
      double.infinity,
      (y, z) => math.min(y, z.rect.center.dy - z.rect.width * 0.54),
    );
    final step = ((plates - 8 - top - 22) / 2).clamp(9.0, 16.0);
    final mid = size.width / 2;
    final stripe = Paint()..color = const Color(0xFF8F8F8C);
    for (var i = 0; i < (_small ? 0 : 3); i++) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(mid, top + 22 + i * step),
          width: size.width * 0.26,
          height: 7,
        ),
        stripe,
      );
    }
    if (size.width > 240) {
      _text(
        canvas,
        skin.text.toUpperCase(),
        Offset(size.width - 69, top + 14),
        12,
        skin.ink,
        spacing: 3,
        maxWidth: 92,
        italic: true,
        weight: FontWeight.w800,
      );
    }
    for (final z in face) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: z.rect.center,
            width: z.rect.width * 1.08,
            height: z.rect.width * 1.08,
          ),
          const Radius.circular(6),
        ),
        Paint()..color = const Color(0xFFD8D7D0),
      );
    }
    final pills = zones.where(
      (z) =>
          z.buttons.contains(PadButton.select) ||
          z.buttons.contains(PadButton.start),
    );
    if (pills.isNotEmpty) {
      final box = pills
          .map((z) => z.rect)
          .reduce((a, b) => a.expandToInclude(b))
          .inflate(_small ? 5 : 12);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          _small
              ? box
              : Rect.fromLTRB(
                  box.left,
                  box.top - 12,
                  box.right,
                  box.bottom + 4,
                ),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0xFFD0CFC8),
      );
    }
  }

  void _dpad(Canvas canvas, Map<PadButton, Rect> arms) {
    final up = arms[PadButton.up]!, down = arms[PadButton.down]!;
    final left = arms[PadButton.left]!;
    final c = Offset(up.center.dx, left.center.dy);
    final arm = up.width * 0.92;
    final reach = (down.bottom - up.top) / 2 * 0.94;
    final f = skin.family;
    if (f != RetroFamily.nes && f != RetroFamily.n64) {
      final dish = _small
          ? reach * 1.04
          : f == RetroFamily.genesis
          ? reach * 1.12
          : reach * 1.22;
      canvas.drawCircle(
        c,
        dish,
        Paint()
          ..color = f == RetroFamily.genesis && !skin.made
              ? const Color(0xFF2A2A2E)
              : skin._well,
      );
      canvas.drawCircle(
        c,
        dish,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.black.withValues(alpha: 0.08),
      );
    }
    final kind = skin.extras.dpad;
    Path cross(Offset at) => kind.path(at, arm, reach);
    var tilt = Offset.zero;
    for (final e in arms.entries) {
      final v = e.value.center - c;
      tilt += v / v.distance * _d({e.key});
    }
    if (tilt.distance > 1) tilt = tilt / tilt.distance;
    final m = tilt.distance;
    _lamp(canvas, cross(c.translate(0, 1)), arm * 0.42, m);
    canvas.drawPath(
      cross(c.translate(0, 3.5)),
      Paint()..color = _shade(skin.dpad, -0.45),
    );
    final at = c + tilt * 1.6 + Offset(0, m * 1.2);
    final shape = cross(at);
    final bounds = Rect.fromCircle(center: at, radius: reach);
    final dir = m < 0.01 ? const Offset(0.7, 0.7) : tilt / m;
    canvas.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-dir.dx, -dir.dy),
          end: Alignment(dir.dx, dir.dy),
          colors: [
            _shade(skin.dpad, 0.07 + 0.10 * m),
            skin.dpad,
            _shade(skin.dpad, -0.08 - 0.26 * m),
          ],
        ).createShader(bounds),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.10 * (1 - m * 0.6)),
    );
    if (kind == DpadShape.disc) {
      canvas.drawPath(
        DpadShape.soft.path(at, arm * 0.86, reach * 0.86),
        Paint()..color = _shade(skin.dpad, -0.10),
      );
    }
    if (kind.joined) {
      canvas.drawCircle(
        at,
        arm * 0.24,
        Paint()..color = _shade(skin.dpad, -0.25),
      );
    }
    for (final e in arms.entries) {
      final v = e.value.center - at;
      final d0 = v / v.distance;
      final perp = Offset(-d0.dy, d0.dx);
      final down = _d({e.key});
      final out = kind == DpadShape.petals ? 0.74 : 0.8;
      final tip = at + d0 * reach * out;
      final base = at + d0 * reach * (out - 0.24);
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo((base + perp * 6).dx, (base + perp * 6).dy)
          ..lineTo((base - perp * 6).dx, (base - perp * 6).dy)
          ..close(),
        Paint()..color = _shade(skin.dpad, 0.16 - 0.22 * down),
      );
    }
  }

  void _faceWell(Canvas canvas, List<PadZone> face) {
    if (face.length < 2) return;
    final f = skin.family;
    final dish = Paint()..color = skin._well;
    if (f == RetroFamily.snes && face.length == 4) {
      final c =
          face.map((z) => z.rect.center).reduce((a, b) => a + b) /
          face.length.toDouble();
      final reach = face
          .map((z) => (z.rect.center - c).distance + z.rect.width / 2)
          .reduce(math.max);
      canvas.drawCircle(c, reach * 1.08, dish);
      return;
    }
    if (face.length == 2 && f != RetroFamily.nes) {
      final a = face[0].rect.center, b = face[1].rect.center;
      final r = face[0].rect.width / 2 * 1.06;
      final v = b - a;
      canvas.save();
      canvas.translate((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      canvas.rotate(math.atan2(v.dy, v.dx));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: v.distance + r * 2,
            height: r * 2,
          ),
          Radius.circular(r),
        ),
        dish,
      );
      canvas.restore();
    }
  }

  void _button(Canvas canvas, PadZone z) {
    final b = z.buttons.first;
    final d = _d(z.buttons);
    final c0 = z.rect.center;
    final r = z.rect.width / 2 * (skin.family == RetroFamily.nes ? 0.8 : 0.86);
    final color = skin.colorOf(b);
    const travel = 3.5;
    if (skin.family == RetroFamily.genesis) {
      canvas.drawCircle(
        c0,
        r + 3,
        Paint()..color = skin.made ? skin.bezel : const Color(0xFF3A3A40),
      );
    }
    final kind = skin.extras.buttons;
    final round = kind == ButtonShape.round;
    _lamp(canvas, kind.path(c0.translate(0, 1), r + 1), r * 0.5, d);
    canvas.drawPath(
      kind.path(c0.translate(0, 1.5), r + 2.2),
      Paint()..color = Colors.black.withValues(alpha: 0.38),
    );
    canvas.drawPath(
      kind.path(c0.translate(0, travel), r),
      Paint()..color = _shade(color, -0.45),
    );
    final c = c0.translate(0, travel * d);
    final face = Color.lerp(color, _shade(color, -0.12), d)!;
    canvas.drawPath(
      kind.path(c, r * (1 - 0.02 * d)),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [
            _shade(face, 0.18 * (1 - d) + 0.03),
            face,
            _shade(face, -0.16 - 0.08 * d),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    if (d > 0.02) {
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = Colors.black.withValues(alpha: 0.28 * d);
      if (round) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r - 1.2),
          math.pi * 1.05,
          math.pi * 0.9,
          false,
          edge,
        );
      } else {
        canvas.drawPath(kind.path(c, r - 1.2), edge);
      }
    }
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    if (round) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.82),
        math.pi * 1.1,
        math.pi * 0.7,
        false,
        shine..color = Colors.white.withValues(alpha: 0.24 * (1 - d)),
      );
    } else {
      canvas.drawPath(
        kind.path(c, r * 0.8),
        shine
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.center,
            colors: [
              Colors.white.withValues(alpha: 0.42 * (1 - d)),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    final label = b.label;
    if (skin.lettersOn) {
      final dark = color.computeLuminance() > 0.45;
      _text(
        canvas,
        label,
        c,
        r * kind.letter,
        skin.family == RetroFamily.genesis
            ? skin.ink
            : dark
            ? const Color(0xCC2A2A30)
            : Colors.white.withValues(alpha: 0.85),
      );
    } else {
      if (_small) return;
      final below = skin.family == RetroFamily.nes
          ? z.rect.width * 0.54 + 12
          : r + 14;
      _text(canvas, label, c0.translate(0, below), 13, skin.ink, spacing: 1);
    }
  }

  void _cButton(Canvas canvas, PadZone z) {
    final d = _d(z.buttons);
    final c0 = z.rect.center;
    final r = z.rect.width / 2 * 0.86;
    final yellow = skin.buttons[PadButton.cUp] ?? const Color(0xFFF2C230);
    canvas.drawCircle(
      c0.translate(0, 1),
      r + 1.8,
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      c0.translate(0, 2.5),
      r,
      Paint()..color = _shade(yellow, -0.45),
    );
    final c = c0.translate(0, 2.5 * d);
    final face = Color.lerp(yellow, _shade(yellow, -0.15), d)!;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [_shade(face, 0.15 * (1 - d)), _shade(face, -0.12)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final dir = switch (z.buttons.first) {
      PadButton.cUp => const Offset(0, -1),
      PadButton.cDown => const Offset(0, 1),
      PadButton.cLeft => const Offset(-1, 0),
      _ => const Offset(1, 0),
    };
    final perp = Offset(-dir.dy, dir.dx);
    final tip = c + dir * r * 0.45, base = c - dir * r * 0.25;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo((base + perp * r * 0.4).dx, (base + perp * r * 0.4).dy)
        ..lineTo((base - perp * r * 0.4).dx, (base - perp * r * 0.4).dy)
        ..close(),
      Paint()
        ..color = _shade(yellow, yellow.computeLuminance() > 0.3 ? -0.65 : 0.7),
    );
  }

  void _stick(Canvas canvas, PadZone z) {
    final c = z.rect.center;
    final base = z.rect.width / 2 * 0.8;
    canvas.drawCircle(c, base, Paint()..color = _shade(skin.shell, -0.22));
    final gate = Path();
    for (var i = 0; i < 8; i++) {
      final a = math.pi / 8 + i * math.pi / 4;
      final p = c + Offset(math.cos(a), math.sin(a)) * base * 0.74;
      i == 0 ? gate.moveTo(p.dx, p.dy) : gate.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      gate..close(),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    final knob = c + stick * base * 0.55;
    final r = base * 0.5;
    canvas.drawCircle(
      knob.translate(0, 3),
      r,
      Paint()..color = Colors.black.withValues(alpha: 0.4),
    );
    canvas.drawCircle(knob, r, Paint()..color = const Color(0xFF8D8D94));
    canvas.drawCircle(knob, r * 0.62, Paint()..color = const Color(0xFF75757C));
    final ridge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.15);
    canvas.drawCircle(knob, r * 0.82, ridge);
  }

  void _rubber(Canvas canvas, PadZone z) {
    final d = _d(z.buttons);
    final rect = Rect.fromCenter(
      center: z.rect.center,
      width: z.rect.width * 0.84,
      height: math.min(z.rect.height * 0.62, 15),
    );
    final f = skin.family;
    final tilt = switch (f) {
      RetroFamily.pocket || RetroFamily.color => -0.44,
      RetroFamily.snes => -0.5,
      _ => 0.0,
    };
    final round = f == RetroFamily.advance || f == RetroFamily.flip;
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(tilt);
    final local = Rect.fromCenter(
      center: Offset.zero,
      width: round ? rect.height * 1.2 : rect.width,
      height: round ? rect.height * 1.2 : rect.height,
    );
    final rr = RRect.fromRectAndRadius(local, Radius.circular(local.height));
    canvas.drawRRect(
      rr.inflate(1.6).shift(const Offset(0, 1)),
      Paint()..color = Colors.black.withValues(alpha: 0.30),
    );
    canvas.drawRRect(
      rr.shift(const Offset(0, 2)),
      Paint()..color = _shade(skin.pill, -0.45),
    );
    final top = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, 2 * d),
        width: local.width * (1 - 0.04 * d),
        height: local.height * (1 - 0.1 * d),
      ),
      Radius.circular(local.height),
    );
    final pill = Color.lerp(skin.pill, _shade(skin.pill, -0.18), d)!;
    canvas.drawRRect(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_shade(pill, 0.12 * (1 - d)), _shade(pill, -0.08)],
        ).createShader(top.outerRect),
    );
    canvas.restore();
    if (_small) return;
    final label = z.buttons.first.label;
    // On the NES they are on a light plate, not on the panel.
    final ink = f == RetroFamily.nes && skin.made
        ? const Color(0xFF3A3A40)
        : skin.ink;
    _text(
      canvas,
      label,
      f == RetroFamily.nes
          ? rect.center.translate(0, -rect.height - 6)
          : rect.center.translate(tilt * -10, rect.height + 8),
      8.5,
      ink,
      spacing: 1,
      angle: tilt,
    );
  }

  void _shoulder(Canvas canvas, PadZone z) {
    final d = _d(z.buttons);
    final rr = RRect.fromRectAndRadius(
      z.rect,
      Radius.circular(z.rect.height / 2),
    );
    final own = skin.buttons[PadButton.l];
    final color = own ?? skin.shoulder;
    canvas.drawRRect(
      rr.shift(const Offset(0, 3)),
      Paint()..color = _shade(color, -0.4),
    );
    final top = rr.shift(Offset(0, 2.6 * d));
    final face = Color.lerp(color, _shade(color, -0.12), d)!;
    canvas.drawRRect(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_shade(face, 0.10 * (1 - d)), _shade(face, -0.06)],
        ).createShader(top.outerRect),
    );
    _text(
      canvas,
      z.buttons.first.label,
      z.rect.center.translate(0, 2.6 * d),
      13,
      own == null && skin.lettersOn && skin.family != RetroFamily.n64
          ? skin.ink
          : (color.computeLuminance() > 0.4
                ? const Color(0xCC2A2A30)
                : Colors.white.withValues(alpha: 0.8)),
    );
  }

  void _menu(Canvas canvas, PadZone z) {
    final on = _on(z.buttons);
    final rr = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: z.rect.center,
        width: math.min(z.rect.width, 52),
        height: math.min(z.rect.height, 26),
      ),
      const Radius.circular(13),
    );
    canvas.drawRRect(
      rr,
      Paint()..color = Colors.black.withValues(alpha: on ? 0.22 : 0.10),
    );
    _orbitMark(canvas, z.rect.center, 22, skin.ink);
  }

  @override
  bool shouldRepaint(covariant RetroPadPainter old) =>
      old.skin != skin ||
      !identical(old.depth, depth) ||
      old.pressed.length != pressed.length ||
      !old.pressed.containsAll(pressed) ||
      old.latched.length != latched.length ||
      old.stick != stick ||
      old.zones.length != zones.length ||
      old.landscape != landscape;
}

class RetroSkinPreview extends StatelessWidget {
  const RetroSkinPreview({super.key, required this.skin, this.radius});
  final RetroSkin skin;

  /// Instead of the corners of its console.
  final double? radius;

  static BorderRadius radiusOf(RetroFamily family) => switch (family) {
    RetroFamily.pocket || RetroFamily.color => const BorderRadius.only(
      topLeft: Radius.circular(10),
      topRight: Radius.circular(10),
      bottomLeft: Radius.circular(10),
      bottomRight: Radius.circular(30),
    ),
    RetroFamily.nes => BorderRadius.circular(6),
    RetroFamily.flip || RetroFamily.ds => BorderRadius.circular(16),
    _ => BorderRadius.circular(40),
  };

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius == null
          ? radiusOf(skin.family)
          : BorderRadius.circular(radius!),
      child: LayoutBuilder(
        builder: (context, c) {
          final size = c.biggest;
          final zones = layoutPad(skin.system, size, landscape: false);
          return CustomPaint(
            size: size,
            painter: RetroPadPainter(
              skin: skin,
              zones: zones,
              pressed: const {},
              latched: const {},
              landscape: false,
              drawShell: true,
            ),
          );
        },
      ),
    );
  }
}
