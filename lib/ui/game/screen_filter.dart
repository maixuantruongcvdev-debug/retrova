import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../../models/models.dart';

class FilterSpec {
  const FilterSpec({
    this.scanlines = 0,
    this.grid = 0,
    this.vignette = 0,
    this.colorMatrix,
    this.overlay,
  });

  final double scanlines;

  final double grid;

  final double vignette;

  final List<double>? colorMatrix;

  final File? overlay;

  static FilterSpec? fromFile(File f) {
    final name = f.path.toLowerCase();
    if (name.endsWith('.png')) return FilterSpec(overlay: f);
    try {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      double v(String k) => ((j[k] as num?)?.toDouble() ?? 0).clamp(0, 1);
      final m = (j['colorMatrix'] as List?)?.map((e) => (e as num).toDouble());
      final overlay = j['overlay'] as String?;
      return FilterSpec(
        scanlines: v('scanlines'),
        grid: v('grid'),
        vignette: v('vignette'),
        colorMatrix: m != null && m.length == 20 ? m.toList() : null,
        overlay: overlay == null ? null : File('${f.parent.path}/$overlay'),
      );
    } on Object {
      return null;
    }
  }
}

abstract final class ScreenFilters {
  static Directory? directory;

  /// For players who cannot tell some colours apart. On top of any filter.
  static ColorHelp help = ColorHelp.off;

  /// What the eye misses, by the model of Machado, Oliveira and Fernandes
  /// (2009), added to the colours it does see.
  static const helpMatrices = <ColorHelp, List<double>>{
    ColorHelp.red: [
      1.000,
      0.000,
      0.000,
      0,
      0,
      0.479,
      0.477,
      0.044,
      0,
      0,
      0.597,
      -0.689,
      1.091,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
    ColorHelp.green: [
      1.437,
      -0.631,
      0.195,
      0,
      0,
      0.000,
      1.000,
      0.000,
      0,
      0,
      -0.184,
      0.186,
      0.998,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
    ColorHelp.blue: [
      0.741,
      -0.407,
      0.666,
      0,
      0,
      0.075,
      0.585,
      0.340,
      0,
      0,
      0.000,
      0.000,
      1.000,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ],
  };

  static const _crt = FilterSpec(
    scanlines: 0.4,
    vignette: 0.45,
    colorMatrix: [
      1.12,
      0,
      0,
      0,
      -6,
      0,
      1.12,
      0,
      0,
      -6,
      0,
      0,
      1.12,
      0,
      -6,
      0,
      0,
      0,
      1,
      0,
    ],
  );

  static const _dmg = FilterSpec(
    grid: 0.25,
    colorMatrix: [
      0.13,
      0.25,
      0.05,
      0,
      30,
      0.15,
      0.36,
      0.07,
      0,
      48,
      0.03,
      0.08,
      0.02,
      0,
      15,
      0,
      0,
      0,
      1,
      0,
    ],
  );

  static const _handheld = FilterSpec(
    grid: 0.3,
    colorMatrix: [
      0.80,
      0.14,
      0.06,
      0,
      12,
      0.08,
      0.78,
      0.14,
      0,
      12,
      0.06,
      0.12,
      0.82,
      0,
      14,
      0,
      0,
      0,
      1,
      0,
    ],
  );

  static const generic = {
    'Scanlines': FilterSpec(scanlines: 0.35),
    'LCD Grid': FilterSpec(grid: 0.35),
  };

  static Map<String, FilterSpec> presetsFor(GameSystem system) =>
      switch (system) {
        GameSystem.gbc => {
          'Original Game Boy': _dmg,
          'Handheld LCD': _handheld,
        },
        GameSystem.gba ||
        GameSystem.nds => {'Handheld LCD': _handheld, 'CRT': _crt},
        _ => {'CRT': _crt, 'Vivid CRT': _vivid},
      };

  static const _vivid = FilterSpec(
    scanlines: 0.3,
    vignette: 0.3,
    colorMatrix: [
      1.25,
      -0.12,
      -0.03,
      0,
      -8,
      -0.06,
      1.2,
      -0.04,
      0,
      -8,
      -0.05,
      -0.1,
      1.25,
      0,
      -8,
      0,
      0,
      0,
      1,
      0,
    ],
  );

  static List<String> imported() {
    final dir = directory;
    if (dir == null || !dir.existsSync()) return const [];
    return [
      for (final f in dir.listSync().whereType<File>())
        if (f.path.toLowerCase().endsWith('.json') ||
            f.path.toLowerCase().endsWith('.png'))
          'file:${f.uri.pathSegments.last}',
    ]..sort();
  }

  static String label(String value) {
    if (!value.startsWith('file:')) return value;
    final name = value.substring(5);
    final dot = name.lastIndexOf('.');
    return dot < 0 ? name : name.substring(0, dot);
  }

  static final _files = <String, FilterSpec?>{};

  static void forgetFiles() => _files.clear();

  static FilterSpec? resolve(String value) {
    if (value == 'Off') return null;
    if (value.startsWith('file:')) {
      return _files.putIfAbsent(value, () {
        final dir = directory;
        if (dir == null) return null;
        final f = File('${dir.path}/${value.substring(5)}');
        return f.existsSync() ? FilterSpec.fromFile(f) : null;
      });
    }
    final known = generic[value];
    if (known != null) return known;
    for (final s in GameSystem.values) {
      final p = presetsFor(s)[value];
      if (p != null) return p;
    }
    return null;
  }
}

class ScreenFilter extends StatelessWidget {
  const ScreenFilter({
    super.key,
    required this.filter,
    required this.rows,
    required this.columns,
    required this.child,
  });

  final String filter;
  final int rows;
  final int columns;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spec = ScreenFilters.resolve(filter);
    final help = ScreenFilters.helpMatrices[ScreenFilters.help];
    final child = help == null
        ? this.child
        : ColorFiltered(
            colorFilter: ColorFilter.matrix(help),
            child: this.child,
          );
    if (spec == null || rows <= 0 || columns <= 0) return child;
    final matrix = spec.colorMatrix;
    final overlay = spec.overlay;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (matrix != null)
          ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: child)
        else
          child,
        if (spec.scanlines > 0 || spec.grid > 0 || spec.vignette > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FilterPainter(
                    spec: spec,
                    rows: rows,
                    columns: columns,
                  ),
                ),
              ),
            ),
          ),
        if (overlay != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Image.file(
                overlay,
                fit: BoxFit.fill,
                gaplessPlayback: true,
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterPainter extends CustomPainter {
  _FilterPainter({
    required this.spec,
    required this.rows,
    required this.columns,
  });
  final FilterSpec spec;
  final int rows;
  final int columns;

  @override
  void paint(Canvas canvas, Size size) {
    final rowH = size.height / rows;
    final colW = size.width / columns;
    if (rowH >= 1.5 && (spec.scanlines > 0 || spec.grid > 0)) {
      if (spec.scanlines > 0) {
        final p = Paint()
          ..color = Color.fromRGBO(0, 0, 0, spec.scanlines)
          ..strokeWidth = rowH * 0.45;
        for (var y = 0; y < rows; y++) {
          final dy = (y + 1) * rowH - p.strokeWidth / 2;
          canvas.drawLine(Offset(0, dy), Offset(size.width, dy), p);
        }
      }
      if (spec.grid > 0) {
        final p = Paint()
          ..color = Color.fromRGBO(0, 0, 0, spec.grid)
          ..strokeWidth = rowH * 0.18;
        for (var y = 1; y < rows; y++) {
          canvas.drawLine(Offset(0, y * rowH), Offset(size.width, y * rowH), p);
        }
        for (var x = 1; x < columns; x++) {
          canvas.drawLine(
            Offset(x * colW, 0),
            Offset(x * colW, size.height),
            p,
          );
        }
      }
    }
    if (spec.vignette > 0) {
      final rect = Offset.zero & size;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.75,
            colors: [
              const Color(0x00000000),
              Color.fromRGBO(0, 0, 0, spec.vignette),
            ],
            stops: const [0.6, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_FilterPainter old) =>
      old.spec != spec || old.rows != rows || old.columns != columns;
}
