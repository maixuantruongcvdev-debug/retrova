import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:orbit_cores/orbit_cores.dart';

import '../models/models.dart';

const orbitVersion = '1.0.0';

class Achievement {
  const Achievement(
    this.id,
    this.title,
    this.description,
    this.points,
    this.unlocked,
    this.badgeUrl,
    this.progress,
  );
  final int id;
  final String title, description;
  final int points;
  final bool unlocked;
  final String badgeUrl, progress;
}

class RetroAchievements extends ChangeNotifier {
  RetroAchievements._();
  static final instance = RetroAchievements._();

  static const _keychain = FlutterSecureStorage();
  static const _userKey = 'ra.user', _tokenKey = 'ra.token';

  String? username;
  int score = 0;
  String? _token;
  bool busy = false;

  String? gameTitle;
  int unlockedCount = 0, totalCount = 0;

  final _unlocks = StreamController<Achievement>.broadcast();
  final _notices = StreamController<String>.broadcast();
  final _resets = StreamController<void>.broadcast();

  bool hardcore = false;

  Stream<String> get notices => _notices.stream;

  Stream<void> get resets => _resets.stream;

  bool hardcoreUnsupported = false;

  bool get hardcoreActive =>
      hardcore && gameTitle != null && !hardcoreUnsupported;

  void setHardcore(bool value) {
    hardcore = value;
    for (final c in _signedInClients) {
      c.hardcore = value;
    }
    _client.hardcore = value;
    notifyListeners();
  }

  Stream<Achievement> get unlocks => _unlocks.stream;

  bool get signedIn => username != null && _token != null;

  RetroAchievementsClient _client = RetroCore.mgbaCore.achievements;
  final Set<RetroAchievementsClient> _signedInClients = {};
  Completer<String?>? _login;
  final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 15);

  Future<void> init() async {
    try {
      username = await _keychain.read(key: _userKey);
      _token = await _keychain.read(key: _tokenKey);
    } on Exception catch (_) {
    }
    notifyListeners();
  }

  void _use(RetroAchievementsClient client) {
    _client = client;
    client.start((id) => _send(client, id));
  }

  Future<String?> signIn(String user, String password) async {
    _use(RetroCore.mgbaCore.achievements);
    busy = true;
    notifyListeners();
    _login = Completer();
    _client.loginWithPassword(user, password);
    final error = await _login!.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => 'The server did not answer.',
    );
    busy = false;
    notifyListeners();
    return error;
  }

  Future<void> signOut() async {
    for (final c in _signedInClients) {
      c.logout();
    }
    _signedInClients.clear();
    username = null;
    _token = null;
    score = 0;
    await _keychain.delete(key: _userKey);
    await _keychain.delete(key: _tokenKey);
    notifyListeners();
  }

  void startGame(
    RetroAchievementsClient client,
    GameSystem system,
    String path,
    Uint8List rom,
  ) {
    gameTitle = null;
    hardcoreUnsupported = false;
    unlockedCount = totalCount = 0;
    if (!signedIn) return;
    _use(client);
    if (!_signedInClients.contains(client)) {
      client.loginWithToken(username!, _token!);
    }
    _coreClause = system.coreClause;
    client.hardcore = hardcore;
    client.beginGame(consoleId(system, path), path, rom);
  }

  void endGame() {
    _client.endGame();
    gameTitle = null;
    notifyListeners();
  }

  void poll() {
    for (var e = _client.nextEvent(); e != null; e = _client.nextEvent()) {
      _handle(e);
    }
  }

  List<Achievement> achievements() => [
    for (final r in _client.achievements())
      if (r.length >= 7)
        Achievement(
          int.tryParse(r[0]) ?? 0,
          r[1],
          r[2],
          int.tryParse(r[3]) ?? 0,
          r[4] == '1',
          r[5],
          r[6],
        ),
  ];

  void _handle(List<String> e) {
    String at(int i) => i < e.length ? e[i] : '';
    switch (e.first) {
      case 'login_ok':
        _signedInClients.add(_client);
        username = at(1);
        _token = at(2);
        score = int.tryParse(at(4)) ?? score;
        unawaited(_keychain.write(key: _userKey, value: username));
        unawaited(_keychain.write(key: _tokenKey, value: _token));
        _login?.complete(null);
        _login = null;
      case 'login_fail':
        _login?.complete(at(1).isEmpty ? 'Sign in failed.' : at(1));
        _login = null;
      case 'game_ok':
        gameTitle = at(1);
        unlockedCount = int.tryParse(at(2)) ?? 0;
        totalCount = int.tryParse(at(3)) ?? 0;
        hardcoreUnsupported = achievements().any(
          (a) => a.title.startsWith('Warning: Unknown Emulator'),
        );
        if (hardcore && hardcoreUnsupported) _client.hardcore = false;
        if (totalCount > 0) {
          _notices.add(
            '$unlockedCount of $totalCount achievements unlocked'
            '${hardcoreActive ? ' · Hardcore' : ''}'
            '${hardcore && hardcoreUnsupported ? ' · Hardcore unavailable' : ''}',
          );
        }
      case 'reset':
        _resets.add(null);
      case 'unlock':
        unlockedCount++;
        _unlocks.add(
          Achievement(
            int.tryParse(at(1)) ?? 0,
            at(2),
            at(3),
            int.tryParse(at(4)) ?? 0,
            true,
            at(5),
            '',
          ),
        );
      default:
        break;
    }
    notifyListeners();
  }

  String? _coreClause;

  @visibleForTesting
  static String userAgent({
    required String os,
    String? core,
    String rcheevos = '',
  }) {
    final version = RegExp(r'\d+(\.\d+)+').firstMatch(os)?[0];
    return [
      'Retrova/$orbitVersion',
      if (version != null) '(iOS $version)',
      ?core,
      if (rcheevos.isNotEmpty) rcheevos,
    ].join(' ');
  }

  Future<void> _send(RetroAchievementsClient client, int id) async {
    final req = client.request(id);
    try {
      final uri = Uri.parse(req.url);
      if (uri.scheme != 'https') throw const HttpException('insecure URL');
      _http.userAgent = userAgent(
        os: Platform.operatingSystemVersion,
        core: _coreClause,
        rcheevos: client.userAgentClause,
      );
      final r = req.post == null
          ? await _http.getUrl(uri)
          : await _http.postUrl(uri);
      if (req.post != null) {
        r.headers.contentType = ContentType.parse(
          req.contentType ?? 'application/x-www-form-urlencoded',
        );
        r.add(utf8.encode(req.post!));
      }
      final res = await r.close().timeout(const Duration(seconds: 30));
      final body = await res.fold<List<int>>([], (a, b) => a..addAll(b));
      client.respond(id, body, res.statusCode);
    } on Exception {
      client.respond(id, const [], -2);
    }
    if (identical(client, _client)) poll();
  }

  static int consoleId(GameSystem system, String path) => switch (system) {
    GameSystem.nes => 7,
    GameSystem.snes => 3,
    GameSystem.gbc => path.toLowerCase().endsWith('.gb') ? 4 : 6,
    GameSystem.gba => 5,
    GameSystem.n64 => 2,
    GameSystem.nds => 18,
    GameSystem.genesis => 1,
  };
}
