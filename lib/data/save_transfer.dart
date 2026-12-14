import 'dart:convert';
import 'dart:typed_data';

import '../models/models.dart';

enum SaveFileKind {
  inGame,

  state,

  unknown,
}

class SaveCheck {
  const SaveCheck(this.kind, {this.data, this.note});
  final SaveFileKind kind;

  final Uint8List? data;

  final String? note;
}

abstract final class SaveTransfer {
  static const _inGame = {'sav', 'srm', 'sa1', 'fla', 'eep', 'sram', 'dsv'};
  static final _state = RegExp(
    r'^(ss\d|st\d|state\d*|sgm|svs|ml\d|mst|ds\d|dst|gqs|frz|zst|zs\d)$',
  );

  static const gbaSizes = [512, 8192, 32768, 65536, 131072];

  static String _ext(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  static bool looksLikeSave(String name) => _inGame.contains(_ext(name));

  static SaveCheck check(String name, Uint8List bytes, GameSystem system) {
    final ext = _ext(name);
    if (_state.hasMatch(ext)) {
      return const SaveCheck(
        SaveFileKind.state,
        note:
            'This is a save state. Save states only work in the emulator '
            'that made them. In that app, save in the game itself, then '
            'bring over its .sav file.',
      );
    }
    if (!_inGame.contains(ext)) {
      return const SaveCheck(
        SaveFileKind.unknown,
        note: 'Pick the game’s save file (.sav or .srm).',
      );
    }
    var data = bytes;
    String? note;
    const desmume = '|-DESMUME SAVE-|';
    if (data.length > 122 &&
        latin1.decode(data.sublist(data.length - 16), allowInvalid: true) ==
            desmume) {
      data = Uint8List.sublistView(data, 0, data.length - 122);
      note = 'Removed DeSmuME’s footer.';
    }
    if (system == GameSystem.gba) {
      final size = _gbaSize(data.length);
      if (size == null) {
        return SaveCheck(
          SaveFileKind.unknown,
          note:
              'A GBA save is 512 B, 8, 32, 64 or 128 KB; this one is '
              '${data.length} bytes.',
        );
      }
      if (size != data.length) {
        data = Uint8List.sublistView(data, 0, size);
        note = 'Removed the clock data after the save.';
      }
    }
    if (data.isEmpty) {
      return const SaveCheck(SaveFileKind.unknown, note: 'The file is empty.');
    }
    return SaveCheck(SaveFileKind.inGame, data: data, note: note);
  }

  static int? _gbaSize(int length) {
    for (final s in gbaSizes) {
      if (length == s || length == s + 16) return s;
    }
    return null;
  }

  static Game? matchGame(String fileName, List<Game> games) {
    final dot = fileName.lastIndexOf('.');
    final base = _key(dot < 0 ? fileName : fileName.substring(0, dot));
    final hits = [
      for (final g in games)
        if (_key(g.name) == base) g,
    ];
    return hits.length == 1 ? hits.first : null;
  }

  static String _key(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
