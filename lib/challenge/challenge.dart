import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/models.dart';
import 'ghost.dart';

class ScoreSpec {
  const ScoreSpec({required this.offset, this.bytes = 2, this.format = 'bcd'});
  final int offset;
  final int bytes;

  final String format;

  factory ScoreSpec.fromJson(Map<String, dynamic> j) => ScoreSpec(
    offset: j['offset'] as int,
    bytes: j['bytes'] as int? ?? 2,
    format: j['format'] as String? ?? 'bcd',
  );

  int read(Uint8List ram) {
    if (offset + bytes > ram.length) return 0;
    var v = 0;
    for (var i = bytes - 1; i >= 0; i--) {
      final b = ram[offset + i];
      v = format == 'bcd' ? v * 100 + (b >> 4) * 10 + (b & 15) : v * 256 + b;
    }
    return v;
  }
}

class FeaturedGame {
  const FeaturedGame({
    required this.index,
    required this.id,
    required this.title,
    required this.challenge,
    required this.system,
    required this.rom,
    required this.seconds,
    required this.rules,
    required this.author,
    required this.score,
    this.seedAt,
  });

  final int index;
  final String id;
  final String title;

  final String challenge;
  final GameSystem system;
  final String rom;
  final int seconds;
  final String rules;
  final String author;
  final ScoreSpec score;

  /// Where in memory the game reads the number of the run from.
  final int? seedAt;

  String get gameId => 'featured-$id';

  static List<FeaturedGame>? _catalog;

  static Future<List<FeaturedGame>> catalog() async {
    if (_catalog != null) return _catalog!;
    final list = jsonDecode(
      await rootBundle.loadString('assets/featured/featured.json'),
    ) as List;
    return _catalog = [
      for (var i = 0; i < list.length; i++)
        FeaturedGame.fromJson(i, list[i] as Map<String, dynamic>),
    ];
  }

  factory FeaturedGame.fromJson(int index, Map<String, dynamic> j) =>
      FeaturedGame(
        index: index,
        id: j['id'] as String,
        title: j['title'] as String,
        challenge: j['challenge'] as String? ?? j['title'] as String,
        system: GameSystem.values.byName(j['system'] as String),
        rom: j['rom'] as String,
        seconds: j['seconds'] as int? ?? 60,
        rules: j['rules'] as String? ?? '',
        author: j['author'] as String? ?? '',
        score: ScoreSpec.fromJson(j['score'] as Map<String, dynamic>),
        seedAt: j['seed'] as int?,
      );

  Future<Uint8List> romBytes() async =>
      (await rootBundle.load('assets/featured/$rom')).buffer.asUint8List();
}

class Challenge {
  const Challenge({
    required this.game,
    required this.score,
    required this.seconds,
    this.seed = 0,
    this.from,
    this.ghost,
  });

  final int game;
  final int score;
  final int seconds;

  /// The number of the run, 0 to 255. The same one brings the same lights,
  /// comets or steps in the same order.
  final int seed;

  final String? from;

  /// How the score went. Only in links, a code is too short for it.
  final RunTrace? ghost;

  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  String get code {
    final s = score.clamp(0, 0xFFFF);
    final bytes = [game & 0xFF, seed & 0xFF, s >> 8, s & 0xFF, seconds];
    bytes.add(_crc8(bytes));
    var bits = BigInt.zero;
    for (final b in bytes) {
      bits = (bits << 8) | BigInt.from(b);
    }
    final out = StringBuffer();
    for (var i = 9; i >= 0; i--) {
      out.write(_alphabet[((bits >> (i * 5)) & BigInt.from(31)).toInt()]);
    }
    final c = out.toString();
    return '${c.substring(0, 5)}-${c.substring(5)}';
  }

  static Challenge? fromCode(String text, {String? from, String? ghost}) {
    final clean = text
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    if (clean.length != 10) return null;
    var bits = BigInt.zero;
    for (final ch in clean.split('')) {
      final v = _alphabet.indexOf(ch);
      if (v < 0) return null;
      bits = (bits << 5) | BigInt.from(v);
    }
    final bytes = [
      for (var i = 5; i >= 0; i--)
        ((bits >> (i * 8)) & BigInt.from(255)).toInt(),
    ];
    if (_crc8(bytes.sublist(0, 5)) != bytes[5]) return null;
    final seconds = bytes[4];
    if (seconds == 0) return null;
    final score = (bytes[2] << 8) | bytes[3];
    return Challenge(
      game: bytes[0],
      seed: bytes[1],
      score: score,
      seconds: seconds,
      from: from,
      ghost: RunTrace.decode(ghost, score: score, frames: seconds * 61),
    );
  }

  Uri get link => Uri(
    scheme: 'retrova',
    host: 'challenge',
    path: '/${code.replaceAll('-', '')}',
    queryParameters: switch ({
      if (from != null && from!.isNotEmpty) 'n': from,
      if (ghost != null && !ghost!.isEmpty) 'g': ghost!.encode(),
    }) {
      final q when q.isEmpty => null,
      final q => q,
    },
  );

  static Challenge? fromLink(Uri uri) {
    if (uri.scheme != 'retrova' || uri.host.toLowerCase() != 'challenge') {
      return null;
    }
    final code = uri.pathSegments.firstOrNull ?? uri.queryParameters['c'];
    if (code == null) return null;
    final name = uri.queryParameters['n']?.trim();
    return fromCode(
      code,
      from: name == null || name.isEmpty
          ? null
          : name.substring(0, name.length.clamp(0, 24)),
      ghost: uri.queryParameters['g'],
    );
  }

  String get headline =>
      '${from ?? 'A friend'} scored ${groupDigits(score)}. Can you beat it?';

  static int _crc8(List<int> data) {
    var crc = 0;
    for (final b in data) {
      crc ^= b;
      for (var i = 0; i < 8; i++) {
        crc = crc & 0x80 != 0 ? ((crc << 1) ^ 0x07) & 0xFF : (crc << 1) & 0xFF;
      }
    }
    return crc;
  }
}

String groupDigits(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}
