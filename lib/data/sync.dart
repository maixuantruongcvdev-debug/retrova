import 'dart:convert';
import 'dart:io';

import '../models/models.dart';
import 'store.dart';
import 'sync_remote.dart';

class SyncReport {
  int pulled = 0;
  int pushed = 0;
  int removed = 0;

  @override
  String toString() => '$pulled downloaded, $pushed uploaded, $removed removed';
}

class LibrarySync {
  LibrarySync(this.store, this.remote);

  final OrbitStore store;
  final SyncRemote remote;

  static const _index = 'library.json';
  String _rRom(Game g) => 'games/${g.fileName}';
  String _rSave(String gameId) => 'saves/$gameId.sav';
  String _rState(String id) => 'states/$id.state';
  String _rThumb(String id) => 'states/$id.png';
  String _rArt(String gameId) => 'artwork/$gameId.png';

  Future<void> _drop(String path) async {
    if (remote.has(path)) await remote.delete(path);
  }

  Future<SyncReport> run() async {
    final report = SyncReport();
    await remote.open();
    final index = await _readIndex();
    final saveTimes = <String, DateTime>{
      for (final e in ((index['saveTimes'] as Map?) ?? const {}).entries)
        e.key as String: DateTime.parse(e.value as String),
    };
    final rGames = [
      for (final j in (index['games'] as List? ?? const []))
        Game.fromJson(Map<String, dynamic>.from(j as Map)),
    ];
    final rStates = [
      for (final j in (index['states'] as List? ?? const []))
        SaveState.fromJson(Map<String, dynamic>.from(j as Map)),
    ];
    final rCheats = [
      for (final j in (index['cheats'] as List? ?? const []))
        Cheat.fromJson(Map<String, dynamic>.from(j as Map)),
    ];

    final rSkins = OrbitStore.skinsFrom(index['skins']);

    final rDeleted = ((index['deleted'] as Map?) ?? const {}).map(
      (k, v) => MapEntry(k as String, DateTime.parse(v as String)),
    );
    rDeleted.forEach((id, at) {
      final mine = store.deleted[id];
      if (mine == null || at.isAfter(mine)) store.deleted[id] = at;
    });
    final gone = store.deleted.keys.toSet();
    for (final g in store.games.where((g) => gone.contains(g.id)).toList()) {
      await store.deleteGame(g);
      report.removed++;
    }
    for (final s in store.states.where((s) => gone.contains(s.id)).toList()) {
      await store.deleteState(s);
      report.removed++;
    }
    for (final c in store.cheats.where((c) => gone.contains(c.id)).toList()) {
      await store.deleteCheat(c);
      report.removed++;
    }
    for (final s
        in store.madeSkins.where((s) => gone.contains(s.id)).toList()) {
      await store.deleteSkin(s);
      report.removed++;
    }
    for (final g in rGames.where((g) => gone.contains(g.id))) {
      for (final f in [_rRom(g), _rSave(g.id), _rArt(g.id)]) {
        await _drop(f);
      }
      saveTimes.remove(g.id);
    }
    for (final s in rStates.where((s) => gone.contains(s.id))) {
      for (final f in [_rState(s.id), _rThumb(s.id)]) {
        await _drop(f);
      }
    }

    for (final rg in rGames) {
      if (gone.contains(rg.id)) continue;
      final local = store.gameById(rg.id);
      if (local == null) {
        if (!remote.has(_rRom(rg))) continue;
        await remote.download(_rRom(rg), store.romFile(rg));
        rg.artworkPath = null;
        if (remote.has(_rArt(rg.id))) {
          final art = File('${store.root.path}/artwork/${rg.id}-sync.png');
          await remote.download(_rArt(rg.id), art);
          rg.artworkPath = art.path;
        }
        store.games.add(rg);
        report.pulled++;
      } else {
        final a = local.lastPlayed, b = rg.lastPlayed;
        if (b != null && (a == null || b.isAfter(a))) local.lastPlayed = b;
        if (local.artworkPath == null && remote.has(_rArt(rg.id))) {
          final art = File('${store.root.path}/artwork/${rg.id}-sync.png');
          await remote.download(_rArt(rg.id), art);
          local.artworkPath = art.path;
          report.pulled++;
        }
      }
    }
    for (final g in store.games) {
      if (!remote.has(_rRom(g)) && await store.romFile(g).exists()) {
        await remote.upload(store.romFile(g), _rRom(g));
        report.pushed++;
      }
      final art = g.artworkPath == null ? null : File(g.artworkPath!);
      if (art != null && await art.exists() && !remote.has(_rArt(g.id))) {
        await remote.upload(art, _rArt(g.id));
        report.pushed++;
      }
    }

    for (final g in store.games) {
      final l = store.saveFile(g), r = _rSave(g.id);
      final le = await l.exists(), re = remote.has(r);
      if (!le && !re) continue;
      final lt = le ? await l.lastModified() : DateTime(0);
      final rt = re
          ? saveTimes[g.id] ?? remote.modified(r) ?? DateTime(0)
          : DateTime(0);
      if (lt.difference(rt).inSeconds.abs() < 2) continue;
      if (lt.isAfter(rt)) {
        await remote.upload(l, r);
        saveTimes[g.id] = lt;
        report.pushed++;
      } else {
        await remote.download(r, l);
        await l.setLastModified(rt);
        saveTimes[g.id] = rt;
        report.pulled++;
      }
    }

    final localStates = {for (final s in store.states) s.id};
    for (final rs in rStates) {
      if (gone.contains(rs.id) || localStates.contains(rs.id)) continue;
      if (store.gameById(rs.gameId) == null) continue;
      if (!remote.has(_rState(rs.id))) continue;
      await remote.download(_rState(rs.id), store.stateFile(rs));
      if (remote.has(_rThumb(rs.id))) {
        await remote.download(_rThumb(rs.id), store.stateThumb(rs));
      }
      store.states.add(rs);
      report.pulled++;
    }
    for (final s in store.states) {
      if (!remote.has(_rState(s.id)) && await store.stateFile(s).exists()) {
        await remote.upload(store.stateFile(s), _rState(s.id));
        if (await store.stateThumb(s).exists()) {
          await remote.upload(store.stateThumb(s), _rThumb(s.id));
        }
        report.pushed++;
      }
    }

    for (final rc in rCheats) {
      if (gone.contains(rc.id) || store.gameById(rc.gameId) == null) continue;
      final i = store.cheats.indexWhere((c) => c.id == rc.id);
      if (i < 0) {
        store.cheats.add(rc);
        report.pulled++;
      } else {
        final mine = store.cheats[i].modifiedAt ?? store.cheats[i].createdAt;
        final theirs = rc.modifiedAt ?? rc.createdAt;
        if (theirs.isAfter(mine)) {
          store.cheats[i] = rc;
          report.pulled++;
        }
      }
    }

    for (final rs in rSkins) {
      if (gone.contains(rs.id)) continue;
      final i = store.madeSkins.indexWhere((s) => s.id == rs.id);
      if (i < 0) {
        store.madeSkins.add(rs);
        report.pulled++;
      } else if ((rs.changedAt ?? DateTime(0)).isAfter(
        store.madeSkins[i].changedAt ?? DateTime(0),
      )) {
        store.madeSkins[i] = rs;
        report.pulled++;
      }
    }

    await remote.write(
      _index,
      jsonEncode({
        'version': 1,
        'games': [
          for (final g in store.games) {...g.toJson(), 'artworkPath': null},
        ],
        'states': store.states.map((s) => s.toJson()).toList(),
        'cheats': store.cheats.map((c) => c.toJson()).toList(),
        'skins': store.madeSkins.map((s) => s.toJson()).toList(),
        'deleted': store.deleted.map(
          (k, v) => MapEntry(k, v.toIso8601String()),
        ),
        'saveTimes': saveTimes.map((k, v) => MapEntry(k, v.toIso8601String())),
      }),
    );
    await store.save();
    return report;
  }

  Future<Map<String, dynamic>> _readIndex() async {
    final text = await remote.read(_index);
    if (text == null) return const {};
    try {
      return Map<String, dynamic>.from(jsonDecode(text) as Map);
    } on FormatException {
      return const {};
    }
  }
}
