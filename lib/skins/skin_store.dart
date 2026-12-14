import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import 'controller_skin.dart';

class SkinStore {
  SkinStore(this.root);
  final Directory root;

  static const _pdf = MethodChannel('orbit/pdf');

  Directory get _dir => Directory('${root.path}/skins');

  final Map<String, ControllerSkin> _skins = {};
  bool _loaded = false;

  List<ControllerSkin> all() {
    if (!_loaded) {
      _loaded = true;
      if (_dir.existsSync()) {
        for (final d in _dir.listSync().whereType<Directory>()) {
          final skin = _read(d);
          if (skin != null) _skins[skin.id] = skin;
        }
      }
    }
    return _skins.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  List<ControllerSkin> forSystem(
    GameSystem system, {
    required bool landscape,
  }) => [
    for (final s in all())
      if (s.system == system && s.forOrientation(landscape: landscape) != null)
        s,
  ];

  ControllerSkin? byId(String? id) {
    if (id == null) return null;
    all();
    return _skins[id];
  }

  ControllerSkin? _read(Directory d) {
    final info = File('${d.path}/info.json');
    if (!info.existsSync()) return null;
    try {
      return ControllerSkin.parse(
        jsonDecode(info.readAsStringSync()) as Map<String, dynamic>,
        d.path,
      );
    } on FormatException {
      return null;
    }
  }

  Future<ControllerSkin> import(File file) async {
    final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    final infoEntry = archive.findFile('info.json');
    if (infoEntry == null) {
      throw const FormatException(
        'This file has no info.json, so it is not a controller skin.',
      );
    }
    final info = jsonDecode(
      utf8.decode(infoEntry.content as List<int>),
    ) as Map<String, dynamic>;
    final probe = ControllerSkin.parse(info, '');
    final folder = Directory(
      '${_dir.path}/${probe.id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}',
    );
    if (folder.existsSync()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final name = entry.name
          .split('/')
          .last;
      if (name.isEmpty || name.startsWith('.')) continue;
      await File('${folder.path}/$name')
          .writeAsBytes(entry.content as List<int>);
    }
    for (final rep in probe.representations.values) {
      await _rasterize(folder, rep.image, rep.mappingSize);
      if (File('${folder.path}/${rep.pressedImage}').existsSync()) {
        await _rasterize(folder, rep.pressedImage, rep.mappingSize);
      }
      for (final item in rep.items) {
        final img = item.assetImage;
        if (img == null) continue;
        if (!File('${folder.path}/$img').existsSync()) continue;
        final size = item.assetSize ?? item.frame.size;
        await _rasterize(folder, img, size);
        final pressed = SkinRepresentation.pressedName(img);
        if (File('${folder.path}/$pressed').existsSync()) {
          await _rasterize(folder, pressed, size);
        }
      }
      for (final item in rep.items) {
        final img = item.thumbstickImage;
        if (img != null) {
          await _rasterize(
            folder,
            img,
            item.thumbstickSize ?? const Size(80, 80),
          );
        }
      }
    }
    final skin = ControllerSkin.parse(info, folder.path);
    _skins[skin.id] = skin;
    return skin;
  }

  Future<void> delete(ControllerSkin skin) async {
    _skins.remove(skin.id);
    final d = Directory(skin.directory);
    if (d.existsSync()) await d.delete(recursive: true);
  }

  static String imagePath(ControllerSkin skin, String name) =>
      '${skin.directory}/${name.toLowerCase().endsWith('.pdf') ? '$name.png' : name}';

  Future<void> _rasterize(Directory folder, String name, Size points) async {
    if (!name.toLowerCase().endsWith('.pdf')) return;
    final ok = await _pdf.invokeMethod<bool>('render', {
      'path': '${folder.path}/$name',
      'out': '${folder.path}/$name.png',
      'width': points.width * 3,
      'height': points.height * 3,
    });
    if (ok != true) throw FormatException('Could not draw $name.');
  }
}
