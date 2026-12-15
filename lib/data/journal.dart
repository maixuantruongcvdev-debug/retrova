import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/models.dart';

class PlaySession {
  const PlaySession({
    required this.id,
    required this.gameId,
    required this.name,
    required this.system,
    required this.start,
    required this.seconds,
    this.picture = false,
  });

  final String id;
  final String gameId;
  final String name;
  final GameSystem system;
  final DateTime start;
  final int seconds;
  final bool picture;

  Map<String, dynamic> toJson() => {
    'id': id,
    'gameId': gameId,
    'name': name,
    'system': system.name,
    'start': start.toIso8601String(),
    'seconds': seconds,
    'picture': picture,
  };

  static PlaySession? fromJson(Map<String, dynamic> j) {
    final system = GameSystem.values.asNameMap()[j['system']];
    final start = DateTime.tryParse('${j['start']}');
    if (system == null || start == null) return null;
    return PlaySession(
      id: j['id'],
      gameId: j['gameId'],
      name: j['name'],
      system: system,
      start: start,
      seconds: j['seconds'],
      picture: j['picture'] ?? false,
    );
  }
}

/// What was played, when and for how long. Stays on the device.
class Journal extends ChangeNotifier {
  Journal(Directory root) : _dir = Directory('${root.path}/journal');

  final Directory _dir;

  /// Newest first.
  final List<PlaySession> sessions = [];

  static const _most = 1000, _mostPictures = 150;
  static const shortest = Duration(seconds: 20);

  File get _file => File('${_dir.path}/journal.json');
  File picture(PlaySession s) => File('${_dir.path}/${s.id}.png');

  Future<void> load() async {
    await _dir.create(recursive: true);
    if (!await _file.exists()) return;
    try {
      for (final j in jsonDecode(await _file.readAsString()) as List) {
        final s = PlaySession.fromJson(Map<String, dynamic>.from(j as Map));
        if (s != null) sessions.add(s);
      }
    } on Object catch (e) {
      debugPrint('Journal: $e');
      await _file.rename('${_file.path}.damaged');
    }
  }

  /// Called again for the same [start], it replaces what was there: a game is
  /// also noted when the app goes to the background, as iOS may end it there.
  Future<void> add(
    Game game, {
    required DateTime start,
    required Duration played,
    Uint8List? png,
  }) async {
    if (played < shortest) return;
    final s = PlaySession(
      id: '${start.millisecondsSinceEpoch}',
      gameId: game.id,
      name: game.name,
      system: game.system,
      start: start,
      seconds: played.inSeconds,
      picture: png != null,
    );
    if (png != null) await picture(s).writeAsBytes(png);
    sessions
      ..removeWhere((old) => old.id == s.id)
      ..insert(0, s);
    for (final old in sessions.skip(_mostPictures)) {
      if (old.picture && picture(old).existsSync()) {
        await picture(old).delete();
      }
    }
    if (sessions.length > _most) sessions.length = _most;
    notifyListeners();
    await _save();
  }

  Future<void> remove(PlaySession s) async {
    sessions.remove(s);
    if (picture(s).existsSync()) await picture(s).delete();
    notifyListeners();
    await _save();
  }

  Future<void> clear() async {
    sessions.clear();
    if (await _dir.exists()) await _dir.delete(recursive: true);
    await _dir.create(recursive: true);
    notifyListeners();
  }

  Future<void> _saving = Future.value();

  Future<void> _save() {
    final text = jsonEncode([for (final s in sessions) s.toJson()]);
    Future<void> write() async {
      final fresh = File('${_file.path}.new');
      await fresh.writeAsString(text, flush: true);
      await fresh.rename(_file.path);
    }

    return _saving = _saving.then((_) => write(), onError: (_) => write());
  }

  Week week(DateTime now) => Week(sessions, now);
}

/// The last seven days, today last.
class Week {
  Week(List<PlaySession> all, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    // Days are not always 24 hours long.
    days = [
      for (var i = 6; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    seconds = List.filled(7, 0);
    final byGame = <String, int>{};
    for (final s in all) {
      final at = DateTime(s.start.year, s.start.month, s.start.day);
      final i = days.indexOf(at);
      if (i < 0) continue;
      seconds[i] += s.seconds;
      byGame[s.gameId] = (byGame[s.gameId] ?? 0) + s.seconds;
      names[s.gameId] = s.name;
      count++;
    }
    games = byGame.entries.toList()..sort((a, b) => b.value - a.value);
  }

  late final List<DateTime> days;
  late final List<int> seconds;

  /// Seconds by game, the longest first.
  late final List<MapEntry<String, int>> games;
  final names = <String, String>{};
  int count = 0;

  int get total => seconds.fold(0, (a, b) => a + b);
}

/// 2 h 5 min, 12 min or 40 s.
String playTime(int seconds) {
  final m = seconds ~/ 60;
  if (m == 0) return '$seconds s';
  if (m < 60) return '$m min';
  return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min';
}
