import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'journal.dart';
import 'save_transfer.dart';
import '../core/core_options.dart';
import '../skins/retro_skins.dart';
import '../skins/controller_skin.dart';
import '../skins/skin_store.dart';

class OrbitStore extends ChangeNotifier {
  OrbitStore._(this.root);

  final Directory root;

  late final SkinStore skins = SkinStore(root);
  late final Journal journal = Journal(root);

  ControllerSkin? skinFor(
    GameSystem system, {
    required bool landscape,
  }) => skins.byId(
    settings
        .customSkins['${system.name}.${landscape ? 'landscape' : 'portrait'}'],
  );

  ControllerSkin? controllerSkinFor(
    Game game, {
    required bool landscape,
  }) => skins.byId(
    game.controllerSkinId ??
        settings
            .controllerSkins['${game.system.name}.${landscape ? 'landscape' : 'portrait'}'],
  );

  final List<Game> games = [];
  final List<SaveState> states = [];
  final List<Cheat> cheats = [];

  /// Skins made in Skin Studio, the oldest first.
  List<RetroSkin> get madeSkins => RetroSkin.mine;

  static List<RetroSkin> skinsFrom(Object? json) => [
    for (final j in (json as List?) ?? const [])
      ?RetroSkin.fromJson(Map<String, dynamic>.from(j as Map)),
  ];

  final Map<String, DateTime> deleted = {};
  OrbitSettings settings = OrbitSettings();
  final List<String> errorLog = [];

  String? suspendedGameId;

  static Future<OrbitStore> open() async =>
      openAt(await getApplicationDocumentsDirectory());

  static Future<OrbitStore> openAt(Directory docs) async {
    final store = OrbitStore._(docs);
    for (final d in [
      'games',
      'states',
      'saves',
      'artwork',
      'previews',
      'exports',
      'system',
    ]) {
      await Directory('${docs.path}/$d').create(recursive: true);
    }
    await store._load();
    await store.journal.load();
    for (final f in store.previewsDir.listSync()) {
      final name = f.uri.pathSegments.last;
      if (name.endsWith('.png')) {
        store.previews.add(name.substring(0, name.length - 4));
      }
    }
    await store.importDropped();
    return store;
  }

  File get _db => File('${root.path}/retrova.json');
  File romFile(Game g) => File('${root.path}/games/${g.fileName}');
  File stateFile(SaveState s) => File('${root.path}/states/${s.id}.state');
  File stateThumb(SaveState s) => File('${root.path}/states/${s.id}.png');
  File saveFile(Game g) => File('${root.path}/saves/${g.id}.sav');

  Future<Game> addPatchedGame(Game original, Uint8List rom, String name) async {
    final id = newId();
    final ext = original.fileName.split('.').last;
    final g = Game(
      id: id,
      name: name,
      system: original.system,
      fileName: '$id.$ext',
      addedAt: DateTime.now(),
      artworkPath: null,
    );
    await romFile(g).writeAsBytes(rom, flush: true);
    games.add(g);
    await save();
    return g;
  }

  Future<void> importSave(Game g, Uint8List data) async {
    final f = saveFile(g);
    await f.parent.create(recursive: true);
    if (await f.exists()) await f.copy('${f.path}.bak');
    await f.writeAsBytes(data, flush: true);
    notifyListeners();
  }

  /// Games with a cover made from their own title screen.
  final previews = <String>{};
  Directory get previewsDir => Directory('${root.path}/previews');
  File previewFile(String gameId) => File('${previewsDir.path}/$gameId.png');

  Future<void> savePreview(String gameId, Uint8List png) async {
    await previewFile(gameId).writeAsBytes(png, flush: true);
    previews.add(gameId);
    notifyListeners();
  }

  void coversChanged() => notifyListeners();

  Directory get exportsDir => Directory('${root.path}/exports');

  Directory get systemDir => Directory('${root.path}/system');

  Directory get n64Dir => Directory('${systemDir.path}/Mupen64plus');

  Future<N64Config> n64Config() async {
    final cfg = File('${n64Dir.path}/mupen64plus.cfg');
    try {
      if (!await cfg.exists()) {
        await Directory('${n64Dir.path}/hires_texture').create(recursive: true);
        await Directory('${n64Dir.path}/cache').create(recursive: true);
        await cfg.writeAsString(N64Config.template);
      }
      return N64Config.parse(await cfg.readAsString());
    } on FileSystemException {
      return const N64Config();
    }
  }

  Future<void> _load() async {
    RetroSkin.mine.clear();
    if (!await _db.exists()) return;
    try {
      final j = jsonDecode(await _db.readAsString()) as Map<String, dynamic>;
      games.addAll((j['games'] as List).map((e) => Game.fromJson(e)));
      states.addAll((j['states'] as List).map((e) => SaveState.fromJson(e)));
      for (final g in games) {
        // iOS can move the app's folder in an update; the file name stays.
        final old = g.artworkPath;
        if (old == null || File(old).existsSync()) continue;
        final moved = '${root.path}/artwork/${old.split('/').last}';
        if (File(moved).existsSync()) g.artworkPath = moved;
      }
      for (final s in states) {
        if (s.core == null && gameById(s.gameId)?.system == GameSystem.gbc) {
          s.core = 'mGBA';
        }
      }
      cheats.addAll((j['cheats'] as List).map((e) => Cheat.fromJson(e)));
      madeSkins.addAll(skinsFrom(j['skins']));
      settings = OrbitSettings.fromJson(j['settings'] ?? {});
      deleted.addAll(
        ((j['deleted'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(k as String, DateTime.parse(v as String)),
        ),
      );
      // Whoever already has games knows their way around.
      if (games.isNotEmpty) settings.welcomed = true;
    } catch (e) {
      log('Failed to read library: $e');
      // The next save would write over it.
      await _db.copy('${_db.path}.damaged');
    }
  }

  Future<void> _saving = Future.value();

  Future<void> save() {
    notifyListeners();
    final text = jsonEncode({
      'games': games.map((g) => g.toJson()).toList(),
      'states': states.map((s) => s.toJson()).toList(),
      'cheats': cheats.map((c) => c.toJson()).toList(),
      'skins': madeSkins.map((s) => s.toJson()).toList(),
      'settings': settings.toJson(),
      'deleted': deleted.map((k, v) => MapEntry(k, v.toIso8601String())),
    });
    // One at a time, and into a new file that then takes the old one's place:
    // iOS can end the app in the middle of a write.
    return _saving = _saving.then(
      (_) => _write(text),
      onError: (_) => _write(text),
    );
  }

  Future<void> _write(String text) async {
    final fresh = File('${_db.path}.new');
    await fresh.writeAsString(text, flush: true);
    await fresh.rename(_db.path);
  }

  void log(String message) {
    errorLog.add('[${DateTime.now().toIso8601String()}] $message');
  }

  static String newId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  Future<int> importDropped() async {
    if (_importingDropped) return 0;
    _importingDropped = true;
    try {
      final files = <File>[
        for (final dir in [root, Directory('${root.path}/Inbox')])
          if (dir.existsSync())
            for (final e in dir.listSync())
              if (e is File) e,
      ];
      String ext(File f) =>
          f.uri.pathSegments.last.split('.').last.toLowerCase();
      final games = [
        for (final f in files)
          if (GameSystem.forExtension(ext(f)) != null ||
              ext(f) == 'zip' ||
              SaveTransfer.looksLikeSave(f.path))
            f,
      ];
      final skinFiles = [
        for (final f in files)
          if (ext(f) == 'manicskin') f,
      ];
      if (games.isEmpty && skinFiles.isEmpty) return 0;
      var added = 0;
      if (games.isNotEmpty) {
        final skipped = await importGames(games);
        added += games.length - skipped.length;
      }
      for (final f in skinFiles) {
        try {
          await skins.import(f);
          added++;
        } on FormatException catch (e) {
          log('Skin ${f.uri.pathSegments.last}: ${e.message}');
        }
      }
      for (final f in [...games, ...skinFiles]) {
        if (f.existsSync()) await f.delete();
      }
      notifyListeners();
      return added;
    } finally {
      _importingDropped = false;
    }
  }

  bool _importingDropped = false;

  final List<String> lastImportedSaves = [];

  Future<List<String>> importGames(List<File> files) async {
    lastImportedSaves.clear();
    final skipped = <String>[];
    final unzipped = <Directory>[];
    final expanded = <File>[];
    for (final f in files) {
      if (!f.path.toLowerCase().endsWith('.zip')) {
        expanded.add(f);
        continue;
      }
      final inside = await _unzipGames(f);
      if (inside == null) {
        skipped.add(f.uri.pathSegments.last);
      } else {
        unzipped.add(inside.$1);
        expanded.addAll(inside.$2);
      }
    }
    final saves = [
      for (final f in expanded)
        if (SaveTransfer.looksLikeSave(f.uri.pathSegments.last)) f,
    ];
    expanded.removeWhere(saves.contains);
    try {
      final result = await _importFiles(expanded, skipped);
      for (final f in saves) {
        final name = f.uri.pathSegments.last;
        final game = SaveTransfer.matchGame(name, games);
        final check = game == null
            ? null
            : SaveTransfer.check(name, await f.readAsBytes(), game.system);
        if (game == null || check?.kind != SaveFileKind.inGame) {
          result.add(name);
          continue;
        }
        await importSave(game, check!.data!);
        lastImportedSaves.add(game.name);
      }
      return result;
    } finally {
      for (final d in unzipped) {
        if (await d.exists()) await d.delete(recursive: true);
      }
    }
  }

  Future<(Directory, List<File>)?> _unzipGames(File zip) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
    } on FormatException {
      return null;
    }
    final dir = await Directory.systemTemp.createTemp('orbit_zip');
    final out = <File>[];
    for (final entry in archive.files) {
      final name = entry.name.split('/').last;
      if (!entry.isFile || name.startsWith('.')) continue;
      final dot = name.lastIndexOf('.');
      if (dot < 0 || GameSystem.forExtension(name.substring(dot + 1)) == null) {
        continue;
      }
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(entry.content as List<int>);
      out.add(file);
    }
    if (out.isEmpty) {
      await dir.delete(recursive: true);
      return null;
    }
    return (dir, out);
  }

  Future<List<String>> _importFiles(
    List<File> files,
    List<String> skipped,
  ) async {
    for (final f in files) {
      final base = f.uri.pathSegments.last;
      final dot = base.lastIndexOf('.');
      final ext = dot < 0 ? '' : base.substring(dot + 1);
      final system = GameSystem.forExtension(ext);
      if (system == null) {
        skipped.add(base);
        continue;
      }
      final id = newId();
      final g = Game(
        id: id,
        name: dot < 0 ? base : base.substring(0, dot),
        system: system,
        fileName: '$id.$ext',
        addedAt: DateTime.now(),
      );
      await f.copy(romFile(g).path);
      games.add(g);
    }
    await save();
    return skipped;
  }

  List<Game> gamesFor(GameSystem s) =>
      _sorted(games.where((g) => g.system == s));
  List<Game> get favorites => _sorted(games.where((g) => g.favorite));
  List<Game> get gamesSorted => _sorted(games);
  List<Game> get recentlyPlayed {
    final list = games.where((g) => g.lastPlayed != null).toList()
      ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
    return list.take(12).toList();
  }

  List<GameSystem> get systemsInLibrary =>
      GameSystem.values.where((s) => games.any((g) => g.system == s)).toList();

  List<Game> _sorted(Iterable<Game> it) {
    final list = it.toList();
    if (settings.librarySort == 'recent') {
      list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    } else {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return list;
  }

  Game? gameById(String id) => games.where((g) => g.id == id).firstOrNull;

  Future<void> deleteGame(Game g) async {
    final now = DateTime.now();
    deleted[g.id] = now;
    for (final s in states.where((s) => s.gameId == g.id)) {
      deleted[s.id] = now;
    }
    for (final c in cheats.where((c) => c.gameId == g.id)) {
      deleted[c.id] = now;
    }
    games.remove(g);
    for (final s in states.where((s) => s.gameId == g.id).toList()) {
      await _deleteStateFiles(s);
      states.remove(s);
    }
    cheats.removeWhere((c) => c.gameId == g.id);
    for (final f in [
      romFile(g),
      saveFile(g),
      previewFile(g.id),
      File('${previewsDir.path}/${g.id}.try'),
      if (g.artworkPath != null) File(g.artworkPath!),
    ]) {
      if (await f.exists()) await f.delete();
    }
    previews.remove(g.id);
    if (suspendedGameId == g.id) suspendedGameId = null;
    await save();
  }

  Future<void> setArtwork(Game g, Uint8List bytes) async {
    final f = File(
      '${root.path}/artwork/${g.id}-${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await f.writeAsBytes(bytes);
    g.artworkPath = f.path;
    await save();
  }

  List<SaveState> statesFor(String gameId, {StateKind? kind}) {
    final list =
        states
            .where(
              (s) => s.gameId == gameId && (kind == null || s.kind == kind),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<SaveState> addState(
    String gameId,
    StateKind kind,
    Uint8List data,
    Uint8List? thumbPng,
  ) async {
    if (kind == StateKind.quick) {
      for (final old in statesFor(gameId, kind: StateKind.quick)) {
        deleted[old.id] = DateTime.now();
        await _deleteStateFiles(old);
        states.remove(old);
      }
    }
    if (kind == StateKind.auto) {
      final autos = statesFor(gameId, kind: StateKind.auto);
      for (final old in autos.skip(3)) {
        deleted[old.id] = DateTime.now();
        await _deleteStateFiles(old);
        states.remove(old);
      }
    }
    final s = SaveState(
      id: newId(),
      gameId: gameId,
      kind: kind,
      createdAt: DateTime.now(),
      coreVersion: gameById(gameId)?.system.coreVersion,
      core: gameById(gameId)?.system.coreName,
    );
    await stateFile(s).writeAsBytes(data);
    if (thumbPng != null) await stateThumb(s).writeAsBytes(thumbPng);
    states.add(s);
    await save();
    return s;
  }

  Future<void> replaceStateData(SaveState s, Uint8List data) async {
    s.coreVersion = gameById(s.gameId)?.system.coreVersion;
    s.core = gameById(s.gameId)?.system.coreName;
    await stateFile(s).writeAsBytes(data);
    await save();
  }

  bool isCompatible(SaveState s) {
    final system = gameById(s.gameId)?.system;
    if (system == null) return true;
    if (s.core != null && s.core != system.coreName) return false;
    return s.coreVersion == null || s.coreVersion == system.coreVersion;
  }

  Future<File> exportStateForEmulators(SaveState s) async {
    final g = gameById(s.gameId);
    final base = (g?.name ?? 'state').replaceAll('/', '-');
    final out = File('${exportsDir.path}/$base.state');
    return stateFile(s).copy(out.path);
  }

  Future<void> deleteState(SaveState s) async {
    deleted[s.id] = DateTime.now();
    await _deleteStateFiles(s);
    states.remove(s);
    for (final g in games.where((g) => g.previewStateId == s.id)) {
      g.previewStateId = null;
    }
    await save();
  }

  Future<void> _deleteStateFiles(SaveState s) async {
    for (final f in [stateFile(s), stateThumb(s)]) {
      if (await f.exists()) await f.delete();
    }
  }

  Future<File> exportState(SaveState s) async {
    final name = (s.name ?? 'state-${s.createdAt.millisecondsSinceEpoch}')
        .replaceAll('/', '-');
    final out = File('${exportsDir.path}/$name.orbitstate');
    return stateFile(s).copy(out.path);
  }

  List<Cheat> cheatsFor(String gameId) {
    return cheats.where((c) => c.gameId == gameId).toList();
  }

  Future<void> upsertCheat(Cheat c) async {
    if (!cheats.contains(c)) cheats.add(c);
    c.modifiedAt = DateTime.now();
    await save();
  }

  Future<void> deleteCheat(Cheat c) async {
    deleted[c.id] = DateTime.now();
    cheats.remove(c);
    await save();
  }

  /// Keeps [skin], in place of an older version of it. Returns what was kept.
  Future<RetroSkin> saveSkin(RetroSkin skin) async {
    final kept = skin.remade(
      id: skin.id.startsWith(RetroSkin.madePrefix)
          ? skin.id
          : '${RetroSkin.madePrefix}${newId()}',
      changedAt: DateTime.now(),
    );
    final i = madeSkins.indexWhere((s) => s.id == kept.id);
    if (i < 0) {
      madeSkins.add(kept);
    } else {
      madeSkins[i] = kept;
    }
    await save();
    return kept;
  }

  /// Whatever used the skin goes back to the standard one.
  Future<void> deleteSkin(RetroSkin skin) async {
    deleted[skin.id] = DateTime.now();
    madeSkins.removeWhere((s) => s.id == skin.id);
    settings.systemSkins.removeWhere((_, id) => id == skin.id);
    for (final g in games.where((g) => g.skinId == skin.id)) {
      g.skinId = null;
    }
    await save();
  }
}

class StoreScope extends InheritedNotifier<OrbitStore> {
  const StoreScope({super.key, required OrbitStore store, required super.child})
    : super(notifier: store);

  static OrbitStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static OrbitStore read(BuildContext context) =>
      (context.getElementForInheritedWidgetOfExactType<StoreScope>()!.widget
              as StoreScope)
          .notifier!;
}
