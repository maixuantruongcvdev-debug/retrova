import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/models.dart';

class DatabaseEntry {
  const DatabaseEntry(this.repo, this.title);

  final String repo;

  final String title;

  Uri get url => Uri.https(
    'raw.githubusercontent.com',
    '/libretro-thumbnails/$repo/master/Named_Boxarts/$title.png',
  );

  @override
  bool operator ==(Object other) =>
      other is DatabaseEntry && other.repo == repo && other.title == title;
  @override
  int get hashCode => Object.hash(repo, title);
}

class GamesDatabase {
  GamesDatabase(this.cacheDir);

  final Directory cacheDir;
  final _titles = <String, List<String>>{};

  static const repos = {
    GameSystem.nes: ['Nintendo_-_Nintendo_Entertainment_System'],
    GameSystem.snes: ['Nintendo_-_Super_Nintendo_Entertainment_System'],
    GameSystem.n64: ['Nintendo_-_Nintendo_64'],
    GameSystem.gbc: ['Nintendo_-_Game_Boy_Color', 'Nintendo_-_Game_Boy'],
    GameSystem.gba: ['Nintendo_-_Game_Boy_Advance'],
    GameSystem.genesis: ['Sega_-_Mega_Drive_-_Genesis'],
    GameSystem.nds: ['Nintendo_-_Nintendo_DS'],
  };

  static const _maxAge = Duration(days: 30);

  Future<List<DatabaseEntry>> entries(GameSystem system) async => [
    for (final repo in repos[system] ?? const <String>[])
      for (final t in await _repoTitles(repo)) DatabaseEntry(repo, t),
  ];

  Future<List<DatabaseEntry>> search(GameSystem system, String query) async =>
      rank(await entries(system), query);

  Future<DatabaseEntry?> exactMatch(GameSystem system, String gameName) async {
    final want = fileSafe(gameName).toLowerCase();
    for (final e in await entries(system)) {
      if (e.title.toLowerCase() == want) return e;
    }
    return null;
  }

  Future<Uint8List?> download(DatabaseEntry e) => _get(e.url);

  static String fileSafe(String name) =>
      name.replaceAll(RegExp(r'[&*/:`<>?\\|"]'), '_');

  static List<String> words(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
      .replaceAll(RegExp(r"[^a-z0-9]+"), ' ')
      .trim()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();

  static List<DatabaseEntry> rank(
    List<DatabaseEntry> all,
    String query, {
    int limit = 80,
  }) {
    final q = words(query);
    if (q.isEmpty) return const [];
    final phrase = q.join(' ');
    final scored = <(DatabaseEntry, double)>[];
    for (final e in all) {
      final t = words(e.title);
      if (t.isEmpty) continue;
      var hits = 0;
      for (final w in q) {
        if (t.any((x) => x == w || (w.length > 2 && x.startsWith(w)))) hits++;
      }
      if (hits == 0) continue;
      final joined = t.join(' ');
      var score = hits / q.length;
      if (joined == phrase) {
        score += 2;
      } else if (joined.startsWith(phrase)) {
        score += 1;
      } else if (joined.contains(phrase)) {
        score += 0.5;
      }
      score -= (t.length - hits).clamp(0, 20) * 0.01;
      scored.add((e, score));
    }
    final full = scored.where((s) => s.$2 >= 0.79).toList();
    final pool = full.isNotEmpty
        ? full
        : scored.where((s) => s.$2 >= 0.49).toList();
    pool.sort((a, b) {
      final c = b.$2.compareTo(a.$2);
      return c != 0 ? c : a.$1.title.compareTo(b.$1.title);
    });
    return [for (final s in pool.take(limit)) s.$1];
  }

  Future<List<String>> _repoTitles(String repo) async {
    final memo = _titles[repo];
    if (memo != null) return memo;
    final cache = File('${cacheDir.path}/gamesdb-$repo.json');
    List<String>? cached;
    if (await cache.exists()) {
      try {
        cached = (jsonDecode(await cache.readAsString()) as List)
            .cast<String>();
      } on FormatException {
        cached = null;
      }
      final fresh =
          DateTime.now().difference(await cache.lastModified()) < _maxAge;
      if (cached != null && fresh) return _titles[repo] = cached;
    }
    try {
      final titles = await _fetchTitles(repo);
      await cacheDir.create(recursive: true);
      await cache.writeAsString(jsonEncode(titles));
      return _titles[repo] = titles;
    } on Object {
      if (cached != null) return _titles[repo] = cached;
      rethrow;
    }
  }

  Future<List<String>> _fetchTitles(String repo) async {
    Future<Map<String, dynamic>> tree(String sha) async {
      final body = await _get(
        Uri.https(
          'api.github.com',
          '/repos/libretro-thumbnails/$repo/git/trees/$sha',
        ),
        json: true,
      );
      if (body == null) throw const HttpException('Games Database unavailable');
      return jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    }

    final root = await tree('master');
    final boxarts = (root['tree'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((e) => e['path'] == 'Named_Boxarts');
    final list = await tree(boxarts['sha'] as String);
    return [
      for (final e in (list['tree'] as List).cast<Map<String, dynamic>>())
        if (e['type'] == 'blob' &&
            e['mode'] != '120000' &&
            (e['path'] as String).endsWith('.png'))
          (e['path'] as String).substring(0, (e['path'] as String).length - 4),
    ];
  }

  static Future<Uint8List?> _get(Uri url, {bool json = false}) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(url);
      req.headers.set(HttpHeaders.userAgentHeader, 'Retrova');
      if (json) {
        req.headers.set(
          HttpHeaders.acceptHeader,
          'application/vnd.github+json',
        );
      }
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final b = BytesBuilder(copy: false);
      await for (final chunk in res) {
        b.add(chunk);
      }
      return b.takeBytes();
    } finally {
      client.close();
    }
  }
}
