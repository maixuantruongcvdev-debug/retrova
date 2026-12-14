import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/cloud_remotes.dart';
import '../data/sync_remote.dart';
import '../models/models.dart';

class CloudAuth {
  CloudAuth._(this.service);

  static final drive = CloudAuth._(SyncService.googleDrive);
  static final dropbox = CloudAuth._(SyncService.dropbox);

  static CloudAuth? of(SyncService s) => switch (s) {
    SyncService.googleDrive => drive,
    SyncService.dropbox => dropbox,
    SyncService.folder => null,
  };

  static const _googleId = String.fromEnvironment('ORBIT_GOOGLE_CLIENT_ID');
  static const _dropboxKey = String.fromEnvironment('ORBIT_DROPBOX_KEY');
  static const _channel = MethodChannel('orbit/auth');
  static const _keychain = FlutterSecureStorage();

  final SyncService service;
  String? _access;
  DateTime _expires = DateTime(0);

  bool get _google => service == SyncService.googleDrive;
  String get _clientId => _google ? _googleId : _dropboxKey;
  String get _keychainKey => 'sync.${service.name}.refresh';

  bool get configured => _clientId.isNotEmpty;

  String get _scheme =>
      _google ? _clientId.split('.').reversed.join('.') : 'db-$_clientId';
  String get _redirect =>
      _google ? '$_scheme:/oauth2redirect' : '$_scheme://2/token';
  Uri get _tokenUrl => Uri.parse(
    _google
        ? 'https://oauth2.googleapis.com/token'
        : 'https://api.dropboxapi.com/oauth2/token',
  );

  SyncRemote remote() => _google ? DriveRemote(token) : DropboxRemote(token);

  static String _random(int n) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final r = Random.secure();
    return List.generate(n, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<String?> signIn() async {
    if (!configured) {
      throw const SyncException('This build of Retrova has no app ID for it.');
    }
    final verifier = _random(64);
    final state = _random(24);
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    final page =
        Uri.parse(
          _google
              ? 'https://accounts.google.com/o/oauth2/v2/auth'
              : 'https://www.dropbox.com/oauth2/authorize',
        ).replace(
          queryParameters: {
            'client_id': _clientId,
            'redirect_uri': _redirect,
            'response_type': 'code',
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            'state': state,
            if (_google)
              'scope': 'https://www.googleapis.com/auth/drive.appdata email',
            if (!_google) 'token_access_type': 'offline',
          },
        );
    final String? back;
    try {
      back = await _channel.invokeMethod<String>('start', {
        'url': page.toString(),
        'scheme': _scheme,
      });
    } on PlatformException catch (e) {
      throw SyncException(e.message ?? 'Sign-in failed.');
    }
    if (back == null) return null;
    final q = Uri.parse(back).queryParameters;
    if (q['state'] != state) throw const SyncException('Sign-in failed.');
    final code = q['code'];
    if (code == null) {
      throw SyncException(
        q['error_description'] ?? q['error'] ?? 'Sign-in failed.',
      );
    }
    final t = await _post({
      'grant_type': 'authorization_code',
      'code': code,
      'client_id': _clientId,
      'redirect_uri': _redirect,
      'code_verifier': verifier,
    });
    final refresh = t['refresh_token'] as String?;
    if (refresh == null) throw const SyncException('Sign-in failed.');
    await _keychain.write(key: _keychainKey, value: refresh);
    _keep(t);
    return _accountName();
  }

  Future<void> signOut() async {
    final refresh = await _keychain.read(key: _keychainKey);
    await _keychain.delete(key: _keychainKey);
    _access = null;
    if (refresh == null) return;
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      if (_google) {
        final req = await http.postUrl(
          Uri.parse('https://oauth2.googleapis.com/revoke'),
        );
        req.headers.contentType = ContentType(
          'application',
          'x-www-form-urlencoded',
        );
        req.write('token=${Uri.encodeQueryComponent(refresh)}');
        await (await req.close()).drain<void>();
      } else {
        final req = await http.postUrl(
          Uri.parse('https://api.dropboxapi.com/2/auth/token/revoke'),
        );
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${await token()}',
        );
        await (await req.close()).drain<void>();
      }
    } on IOException catch (_) {
    } on SyncException catch (_) {
    } finally {
      http.close();
    }
  }

  Future<String> token({bool fresh = false}) async {
    final now = DateTime.now();
    if (!fresh && _access != null && now.isBefore(_expires)) return _access!;
    final refresh = await _keychain.read(key: _keychainKey);
    if (refresh == null) {
      throw const SyncException('Sign in again in Settings › Sync.');
    }
    _keep(
      await _post({
        'grant_type': 'refresh_token',
        'refresh_token': refresh,
        'client_id': _clientId,
      }),
    );
    return _access!;
  }

  void _keep(Map<String, dynamic> t) {
    _access = t['access_token'] as String?;
    if (_access == null) throw const SyncException('Sign in again.');
    final secs = (t['expires_in'] as num?)?.toInt() ?? 3600;
    _expires = DateTime.now().add(Duration(seconds: secs - 60));
  }

  Future<Map<String, dynamic>> _post(Map<String, String> form) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await http.postUrl(_tokenUrl);
      req.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
      );
      req.write(
        form.entries
            .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
            .join('&'),
      );
      final res = await req.close();
      final text = await utf8.decodeStream(res);
      final j = jsonDecode(text);
      final map = j is Map<String, dynamic> ? j : const <String, dynamic>{};
      if (res.statusCode >= 300) {
        if (map['error'] == 'invalid_grant') {
          await _keychain.delete(key: _keychainKey);
          throw const SyncException('Sign in again in Settings › Sync.');
        }
        throw SyncException(
          map['error_description'] as String? ?? 'Sign-in failed.',
        );
      }
      return map;
    } on FormatException {
      throw const SyncException('Sign-in failed.');
    } finally {
      http.close();
    }
  }

  Future<String?> _accountName() async {
    final api = CloudApi(token);
    try {
      if (_google) {
        final j = await api.json(
          'GET',
          Uri.parse(
            'https://www.googleapis.com/drive/v3/about?fields=user(emailAddress,displayName)',
          ),
        );
        final u = j['user'] as Map?;
        return u?['emailAddress'] as String? ??
            u?['displayName'] as String? ??
            'Google Drive';
      }
      final res = await api.send(
        'POST',
        Uri.parse('https://api.dropboxapi.com/2/users/get_current_account'),
        headers: {'Content-Type': 'application/json'},
        bytes: utf8.encode('null'),
      );
      final j = jsonDecode(await utf8.decodeStream(res));
      return (j is Map ? j['email'] as String? : null) ?? 'Dropbox';
    } on SyncException {
      return _google ? 'Google Drive' : 'Dropbox';
    } on FormatException {
      return _google ? 'Google Drive' : 'Dropbox';
    }
  }
}
