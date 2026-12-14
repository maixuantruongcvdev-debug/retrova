import 'package:flutter/painting.dart';

class SkinTheme {
  const SkinTheme({
    required this.id,
    required this.name,
    required this.author,
    required this.body,
    required this.accent,
    required this.accentDeep,
    this.glow = 0.30,
  });

  final String id;
  final String name;
  final String author;

  final List<Color> body;

  final Color accent;
  final Color accentDeep;

  final double glow;

  Uri get link => Uri(scheme: 'retrova', host: 'skin', path: '/$id');

  static SkinTheme byName(String nameOrId) => all.firstWhere(
    (t) => t.name == nameOrId || t.id == nameOrId,
    orElse: () => all.first,
  );

  static SkinTheme? byId(String id) =>
      all.where((t) => t.id == id.toLowerCase()).firstOrNull;

  static const all = [
    SkinTheme(
      id: 'neon',
      name: 'Neon',
      author: 'Retrova',
      body: [Color(0xFF17132A), Color(0xFF0C0B14)],
      accent: Color(0xFF9B6BFF),
      accentDeep: Color(0xFF5B3BFF),
    ),
    SkinTheme(
      id: 'midnight',
      name: 'Midnight',
      author: 'Retrova',
      body: [Color(0xFF050507), Color(0xFF050507)],
      accent: Color(0xFF9B6BFF),
      accentDeep: Color(0xFF5B3BFF),
      glow: 0.10,
    ),
    SkinTheme(
      id: 'aurora',
      name: 'Aurora',
      author: 'Retrova',
      body: [Color(0xFF2B1660), Color(0xFF14102A), Color(0xFF3A1240)],
      accent: Color(0xFF9B6BFF),
      accentDeep: Color(0xFF5B3BFF),
    ),
    SkinTheme(
      id: 'tide',
      name: 'Tide',
      author: 'Retrova',
      body: [Color(0xFF0B2230), Color(0xFF061018)],
      accent: Color(0xFF3FD0E0),
      accentDeep: Color(0xFF1C7C9A),
      glow: 0.25,
    ),
    SkinTheme(
      id: 'ember',
      name: 'Ember',
      author: 'Retrova',
      body: [Color(0xFF2A130C), Color(0xFF120806)],
      accent: Color(0xFFFF8A3D),
      accentDeep: Color(0xFFB4441C),
      glow: 0.25,
    ),
    SkinTheme(
      id: 'chalk',
      name: 'Chalk',
      author: 'Retrova',
      body: [Color(0xFF2C2C2E), Color(0xFF1C1C1E)],
      accent: Color(0xFFF2F2F7),
      accentDeep: Color(0xFF8E8E93),
      glow: 0.12,
    ),
  ];
}
