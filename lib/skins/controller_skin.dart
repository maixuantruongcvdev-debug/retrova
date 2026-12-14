import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;

import '../models/models.dart';

class ControllerSkin {
  ControllerSkin({
    required this.id,
    required this.name,
    required this.system,
    required this.representations,
    required this.directory,
    this.large = const {},
  });

  final String id;
  final String name;
  final GameSystem system;

  final String directory;

  final Map<String, SkinRepresentation> representations;

  final Map<String, SkinRepresentation> large;

  SkinRepresentation? forOrientation({
    required bool landscape,
    bool large = false,
  }) {
    final o = landscape ? 'landscape' : 'portrait';
    return (large ? this.large[o] : null) ?? representations[o];
  }

  static const _gameTypes = {
    'nes': GameSystem.nes,
    'snes': GameSystem.snes,
    'gbc': GameSystem.gbc,
    'gba': GameSystem.gba,
    'n64': GameSystem.n64,
    'ds': GameSystem.nds,
    'genesis': GameSystem.genesis,
  };

  static ControllerSkin parse(Map<String, dynamic> info, String directory) {
    final system =
        _gameTypes['${info['gameTypeIdentifier']}'.split('.').last];
    if (system == null) {
      throw FormatException(
        'Unsupported system: ${info['gameTypeIdentifier']}',
      );
    }
    final reps = info['representations'];
    if (reps is! Map) throw const FormatException('No representations');
    final device = (reps['iphone'] ?? reps['ipad']) as Map?;
    if (device == null) throw const FormatException('No iPhone layout');
    final family = (device['edgeToEdge'] ?? device['standard']) as Map?;
    if (family == null) throw const FormatException('No iPhone layout');
    final parsed = _parseFamily(family);
    var large = const <String, SkinRepresentation>{};
    final ipad = reps['ipad'];
    if (reps['iphone'] != null) {
      final f =
          device['inner'] ??
          (ipad is Map ? ipad['standard'] ?? ipad['edgeToEdge'] : null);
      if (f is Map) {
        try {
          large = _parseFamily(f);
        } on FormatException catch (_) {
        }
      }
    }
    if (parsed.isEmpty) {
      throw const FormatException('No portrait or landscape layout');
    }
    return ControllerSkin(
      id:
          (info['identifier'] as String?) ??
          (info['name'] as String? ?? 'skin'),
      name: (info['name'] as String?) ?? 'Skin',
      system: system,
      representations: parsed,
      directory: directory,
      large: large,
    );
  }

  static Map<String, SkinRepresentation> _parseFamily(Map family) => {
    for (final o in ['portrait', 'landscape'])
      if (family[o] is Map)
        o: SkinRepresentation.parse((family[o] as Map).cast<String, dynamic>()),
  };
}

class SkinRepresentation {
  SkinRepresentation({
    required this.image,
    required this.mappingSize,
    required this.items,
    required this.screens,
    required this.translucent,
    this.menuInsets,
  });

  final EdgeInsets? menuInsets;

  EdgeInsets menuInsetsFor(Size size) {
    final m = menuInsets;
    if (m == null) return EdgeInsets.zero;
    double abs(double v, double dim) => v > 0 && v <= 1 ? v * dim : v;
    return EdgeInsets.fromLTRB(
      abs(m.left, size.width),
      abs(m.top, size.height),
      abs(m.right, size.width),
      abs(m.bottom, size.height),
    );
  }

  final String image;

  String get pressedImage => pressedName(image);

  static String pressedName(String file) {
    final dot = file.lastIndexOf('.');
    return dot < 0
        ? '${file}_pressed'
        : '${file.substring(0, dot)}_pressed${file.substring(dot)}';
  }

  final Size mappingSize;
  final List<SkinItem> items;

  final List<SkinScreen> screens;
  final bool translucent;

  static SkinRepresentation parse(Map<String, dynamic> j) {
    final assets = (j['assets'] as Map?)?.cast<String, dynamic>() ?? const {};
    final image =
        assets['resizable'] ??
        assets['large'] ??
        assets['medium'] ??
        assets['small'];
    if (image is! String) throw const FormatException('Layout has no image');
    final mapping = j['mappingSize'];
    if (mapping is! Map) {
      throw const FormatException('Layout has no mappingSize');
    }
    final edges = _edges(j['extendedEdges']);
    final screens = <SkinScreen>[
      for (final s in (j['screens'] as List?) ?? const [])
        if (s is Map && s['outputFrame'] != null)
          SkinScreen(
            output: _rect(s['outputFrame']),
            input: s['inputFrame'] == null ? null : _rect(s['inputFrame']),
          ),
    ];
    if (screens.isEmpty && j['gameScreenFrame'] != null) {
      screens.add(SkinScreen(output: _rect(j['gameScreenFrame'])));
    }
    return SkinRepresentation(
      image: image,
      mappingSize: Size(_num(mapping['width']), _num(mapping['height'])),
      items: [
        for (final i in (j['items'] as List?) ?? const [])
          if (i is Map) SkinItem.parse(i.cast<String, dynamic>(), edges),
      ],
      screens: screens,
      translucent: j['translucent'] == true,
      menuInsets: _insets(j['menuInsets']),
    );
  }

  static EdgeInsets? _insets(Object? j) {
    if (j is! Map) return null;
    double v(String k) => j[k] is num ? (j[k] as num).toDouble() : 0;
    return EdgeInsets.fromLTRB(v('left'), v('top'), v('right'), v('bottom'));
  }
}

class SkinScreen {
  const SkinScreen({required this.output, this.input});

  final Rect output;

  final Rect? input;
}

enum SkinItemKind { buttons, dpad, thumbstick, touchScreen }

class SkinItem {
  SkinItem({
    required this.kind,
    required this.inputs,
    required this.frame,
    required this.hitFrame,
    this.thumbstickImage,
    this.thumbstickSize,
    this.assetImage,
    this.assetSize,
  });

  final SkinItemKind kind;

  final List<String> inputs;
  final Rect frame;

  final Rect hitFrame;
  final String? thumbstickImage;
  final Size? thumbstickSize;

  final String? assetImage;
  final Size? assetSize;

  static SkinItem parse(Map<String, dynamic> j, SkinEdges defaults) {
    final frame = _rect(j['frame']);
    final e = j['extendedEdges'] == null
        ? defaults
        : _edges(j['extendedEdges'], fallback: defaults);
    final hit = Rect.fromLTRB(
      frame.left - e.left,
      frame.top - e.top,
      frame.right + e.right,
      frame.bottom + e.bottom,
    );
    final raw = j['inputs'];
    final thumb = j['thumbstick'] as Map?;
    final asset = j['asset'] as Map?;
    final assetImage = (asset?['name'] ?? asset?['normal']) as String?;
    final assetSize = asset?['width'] != null && asset?['height'] != null
        ? Size(_num(asset!['width']), _num(asset['height']))
        : null;
    if (raw is Map) {
      final m = raw.cast<String, dynamic>();
      if (m.containsKey('x') || m.containsKey('y')) {
        return SkinItem(
          kind: SkinItemKind.touchScreen,
          inputs: const [],
          frame: frame,
          hitFrame: hit,
        );
      }
      return SkinItem(
        kind: thumb != null ? SkinItemKind.thumbstick : SkinItemKind.dpad,
        inputs: [
          for (final d in ['up', 'down', 'left', 'right']) '${m[d]}',
        ],
        frame: frame,
        hitFrame: hit,
        assetImage: thumb == null ? assetImage : null,
        assetSize: thumb == null ? assetSize : null,
        thumbstickImage: thumb?['name'] as String?,
        thumbstickSize: thumb == null
            ? null
            : Size(_num(thumb['width']), _num(thumb['height'])),
      );
    }
    return SkinItem(
      kind: SkinItemKind.buttons,
      inputs: [for (final i in (raw as List?) ?? const []) '$i'],
      frame: frame,
      hitFrame: hit,
      assetImage: assetImage,
      assetSize: assetSize,
    );
  }

  List<String> inputsAt(Offset p) {
    if (kind == SkinItemKind.buttons) return inputs;
    if (kind != SkinItemKind.dpad) return const [];
    final dx = (p.dx - frame.center.dx) / (frame.width / 2);
    final dy = (p.dy - frame.center.dy) / (frame.height / 2);
    const t = 1 / 3;
    return [
      if (dy < -t) inputs[0],
      if (dy > t) inputs[1],
      if (dx < -t) inputs[2],
      if (dx > t) inputs[3],
    ];
  }
}

PadButton? padButtonForInput(String name) => switch (name) {
  'a' => PadButton.a,
  'b' => PadButton.b,
  'c' => PadButton.c,
  'x' => PadButton.x,
  'y' => PadButton.y,
  'z' => PadButton.z,
  'l' => PadButton.l,
  'r' => PadButton.r,
  'start' => PadButton.start,
  'select' => PadButton.select,
  'menu' => PadButton.menu,
  'up' => PadButton.up,
  'down' => PadButton.down,
  'left' => PadButton.left,
  'right' => PadButton.right,
  'cUp' => PadButton.cUp,
  'cDown' => PadButton.cDown,
  'cLeft' => PadButton.cLeft,
  'cRight' => PadButton.cRight,
  _ => null,
};

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

Rect _rect(Object? v) {
  if (v is! Map) throw const FormatException('Bad frame');
  return Rect.fromLTWH(
    _num(v['x']),
    _num(v['y']),
    _num(v['width']),
    _num(v['height']),
  );
}

SkinEdges _edges(Object? v, {SkinEdges fallback = SkinEdges.zero}) {
  if (v is! Map) return fallback;
  double side(String k, double f) => (v[k] as num?)?.toDouble() ?? f;
  return SkinEdges.fromLTRB(
    side('left', fallback.left),
    side('top', fallback.top),
    side('right', fallback.right),
    side('bottom', fallback.bottom),
  );
}

class SkinEdges {
  const SkinEdges.fromLTRB(this.left, this.top, this.right, this.bottom);
  static const zero = SkinEdges.fromLTRB(0, 0, 0, 0);
  final double left, top, right, bottom;
}
