import 'dart:typed_data';

import '../models/models.dart';
import 'gb_palettes.dart';

bool isOriginalGameBoy(Uint8List rom) =>
    rom.length > 0x143 && rom[0x143] & 0x80 == 0;

Map<String, String> coreOptions(
  Game game,
  Uint8List rom,
  OrbitSettings settings, {
  String wfcDns = '',
  N64Config n64 = const N64Config(),
}) => switch (game.system) {
  GameSystem.gbc => {
    'mgba_gb_model': isOriginalGameBoy(rom) ? 'Game Boy' : 'Autodetect',
    'mgba_sgb_borders': 'OFF',
    'mgba_gb_colors': gbPalettes.containsKey(settings.gbPalette)
        ? settings.gbPalette
        : 'Grayscale',
  },
  GameSystem.nds => {'melonds_orbit_wfc_dns': wfcDns},
  GameSystem.n64 => n64.options(gles2: game.n64Gles2),
  _ => const {},
};

class N64Config {
  const N64Config({
    this.width = 640,
    this.height = 480,
    this.hiresTextures = false,
  });

  final int width, height;
  final bool hiresTextures;

  factory N64Config.parse(String cfg) {
    String? section;
    final values = <String, String>{};
    for (final raw in cfg.split('\n')) {
      final line = raw.split('#').first.trim();
      if (line.startsWith('[') && line.endsWith(']')) {
        section = line.substring(1, line.length - 1);
        continue;
      }
      final eq = line.indexOf('=');
      if (eq < 0 || section == null) continue;
      values['$section.${line.substring(0, eq).trim()}'] = line
          .substring(eq + 1)
          .trim()
          .replaceAll('"', '');
    }
    int? n(String k) => int.tryParse(values[k] ?? '');
    final w = n('Video-General.ScreenWidth') ?? 640;
    final h = n('Video-General.ScreenHeight') ?? 480;
    final tx = values['Video-GLideN64.txHiresEnable'];
    return N64Config(
      width: w.clamp(320, 3840),
      height: h.clamp(240, 2880),
      hiresTextures: tx == '1' || tx?.toLowerCase() == 'true',
    );
  }

  static const template = '''# Retrova N64 settings (Mupen64Plus / GLideN64)
# Edit in the Files app; changes apply the next time a game starts.

[Video-General]
# Rendering resolution
ScreenWidth = 640
ScreenHeight = 480

[Video-GLideN64]
# 1 loads texture packs from Mupen64plus/hires_texture/<game name>/
txHiresEnable = 0
''';

  static const _sizes = [
    320,
    640,
    960,
    1280,
    1440,
    1600,
    1920,
    2240,
    2560,
    2880,
    3200,
    3520,
    3840,
  ];
  String get screenSize {
    final w = _sizes.lastWhere((s) => s <= width, orElse: () => 320);
    return '${w}x${w * 3 ~/ 4}';
  }

  Map<String, String> options({bool gles2 = false}) => {
    'mupen64plus-43screensize': screenSize,
    'mupen64plus-txHiresEnable': hiresTextures ? 'True' : 'False',
    'mupen64plus-txHiresFullAlphaChannel': hiresTextures ? 'True' : 'False',
    'mupen64plus-EnableFBEmulation': gles2 ? 'False' : 'True',
    'mupen64plus-EnableCopyColorToRDRAM': gles2 ? 'Off' : 'Async',
    'mupen64plus-EnableCopyDepthToRDRAM': gles2 ? 'Off' : 'Software',
    'mupen64plus-EnableShadersStorage': gles2 ? 'False' : 'True',
  };
}
