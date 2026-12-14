import 'dart:convert';
import 'dart:io';

import 'sync_remote.dart';

typedef TokenSource = Future<String> Function({bool fresh});

class CloudHttpException extends SyncException {
  const CloudHttpException(super.message, this.status, this.body);
  final int status;
  final String body;
}

class CloudApi {
  CloudApi(this.token);

  final TokenSource token;
  final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..idleTimeout = const Duration(seconds: 20);

  Future<HttpClientResponse> send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    List<int>? bytes,
    File? file,
    int start = 0,
    int? length,
  }) async {
    for (var attempt = 0; ; attempt++) {
      final req = await _http.openUrl(method, url);
      req.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token(fresh: attempt > 0)}',
      );
      headers.forEach(req.headers.set);
      if (file != null) {
        final n = length ?? await file.length() - start;
        req.contentLength = n;
        await req.addStream(file.openRead(start, start + n));
      } else {
        final body = bytes ?? const <int>[];
        req.contentLength = body.length;
        req.add(body);
      }
      final res = await req.close();
      if (res.statusCode == 401 && attempt == 0) {
        await res.drain<void>();
        continue;
      }
      if (res.statusCode >= 300) {
        final body = await utf8.decodeStream(res);
        throw CloudHttpException(
          _reason(body, res.statusCode),
          res.statusCode,
          body,
        );
      }
      return res;
    }
  }

  Future<Map<String, dynamic>> json(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    Object? body,
    File? file,
    int start = 0,
    int? length,
  }) async {
    final res = await send(
      method,
      url,
      headers: {
        if (body != null) 'Content-Type': 'application/json; charset=utf-8',
        ...headers,
      },
      bytes: body == null ? null : utf8.encode(jsonEncode(body)),
      file: file,
      start: start,
      length: length,
    );
    final text = await utf8.decodeStream(res);
    if (text.isEmpty) return const {};
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  Future<void> save(HttpClientResponse res, File to) async {
    final part = File('${to.path}.part');
    await res.pipe(part.openWrite());
    await part.rename(to.path);
  }

  static String _reason(String body, int status) {
    try {
      final j = jsonDecode(body);
      if (j is Map) {
        final e = j['error'];
        if (e is Map && e['message'] is String) return e['message'] as String;
        if (j['error_summary'] is String) return j['error_summary'] as String;
        if (j['error_description'] is String) {
          return j['error_description'] as String;
        }
      }
    } on FormatException catch (_) {
    }
    return 'The server answered $status.';
  }
}

class _Listing {
  final ids = <String, String>{};
  final times = <String, DateTime>{};
}

class DriveRemote implements SyncRemote {
  DriveRemote(TokenSource token, {String host = 'https://www.googleapis.com'})
    : _api = CloudApi(token),
      _files = Uri.parse('$host/drive/v3/files'),
      _upload = '$host/upload/drive/v3/files';

  final CloudApi _api;
  var _list = _Listing();

  final Uri _files;
  final String _upload;

  @override
  Future<void> open() async {
    final list = _Listing();
    String? page;
    do {
      final j = await _api.json(
        'GET',
        _files.replace(
          queryParameters: {
            'spaces': 'appDataFolder',
            'fields': 'nextPageToken,files(id,name,modifiedTime)',
            'pageSize': '1000',
            'pageToken': ?page,
          },
        ),
      );
      for (final f in (j['files'] as List? ?? const [])) {
        final m = f as Map;
        final name = m['name'] as String;
        final at = DateTime.parse(m['modifiedTime'] as String);
        final seen = list.times[name];
        if (seen != null && seen.isAfter(at)) continue;
        list.ids[name] = m['id'] as String;
        list.times[name] = at;
      }
      page = j['nextPageToken'] as String?;
    } while (page != null);
    _list = list;
  }

  @override
  bool has(String path) => _list.ids.containsKey(path);

  @override
  DateTime? modified(String path) => _list.times[path];

  @override
  Future<void> download(String path, File to) async {
    final id = _list.ids[path];
    if (id == null) throw SyncException('$path is missing.');
    final res = await _api.send(
      'GET',
      _files.replace(
        path: '${_files.path}/$id',
        queryParameters: {'alt': 'media'},
      ),
    );
    await _api.save(res, to);
  }

  @override
  Future<void> upload(File from, String path) async {
    final id = _list.ids[path];
    final start = await _api.send(
      id == null ? 'POST' : 'PATCH',
      Uri.parse(
        '$_upload${id == null ? '' : '/$id'}'
        '?uploadType=resumable&fields=id,modifiedTime',
      ),
      headers: {
        'Content-Type': 'application/json; charset=utf-8',
        'X-Upload-Content-Type': 'application/octet-stream',
      },
      bytes: utf8.encode(
        jsonEncode(
          id == null
              ? {
                  'name': path,
                  'parents': ['appDataFolder'],
                }
              : const <String, Object>{},
        ),
      ),
    );
    await start.drain<void>();
    final session = start.headers.value('location');
    if (session == null) throw const SyncException('Drive refused the upload.');
    final done = await _api.json(
      'PUT',
      Uri.parse(session),
      headers: {'Content-Type': 'application/octet-stream'},
      file: from,
    );
    _list.ids[path] = done['id'] as String? ?? id ?? '';
    _list.times[path] =
        DateTime.tryParse(done['modifiedTime'] as String? ?? '') ??
        DateTime.now();
  }

  @override
  Future<void> delete(String path) async {
    final id = _list.ids.remove(path);
    _list.times.remove(path);
    if (id == null) return;
    final res = await _api.send(
      'DELETE',
      _files.replace(path: '${_files.path}/$id'),
    );
    await res.drain<void>();
  }

  @override
  Future<String?> read(String path) => _readVia(this, path);

  @override
  Future<void> write(String path, String text) => _writeVia(this, path, text);
}

class DropboxRemote implements SyncRemote {
  DropboxRemote(
    TokenSource token, {
    this.rpc = 'https://api.dropboxapi.com/2',
    this.content = 'https://content.dropboxapi.com/2',
    this.single = 150 << 20,
    this.part = 32 << 20,
  }) : _api = CloudApi(token);

  final CloudApi _api;
  var _list = _Listing();

  final String rpc;
  final String content;

  final int single;
  final int part;

  static String _key(String path) => path.toLowerCase();

  static String _arg(Object value) => jsonEncode(value).replaceAllMapped(
    RegExp(r'[^\x00-\x7F]'),
    (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
  );

  @override
  Future<void> open() async {
    final list = _Listing();
    Map<String, dynamic> j;
    try {
      j = await _api.json(
        'POST',
        Uri.parse('$rpc/files/list_folder'),
        body: {'path': '', 'recursive': true, 'limit': 2000},
      );
    } on CloudHttpException catch (e) {
      if (e.status == 409 && e.body.contains('not_found')) {
        _list = list;
        return;
      }
      rethrow;
    }
    while (true) {
      for (final f in (j['entries'] as List? ?? const [])) {
        final m = f as Map;
        if (m['.tag'] != 'file') continue;
        final path = (m['path_lower'] as String).substring(1);
        list.ids[path] = m['id'] as String;
        list.times[path] = DateTime.parse(m['server_modified'] as String);
      }
      if (j['has_more'] != true) break;
      j = await _api.json(
        'POST',
        Uri.parse('$rpc/files/list_folder/continue'),
        body: {'cursor': j['cursor']},
      );
    }
    _list = list;
  }

  @override
  bool has(String path) => _list.ids.containsKey(_key(path));

  @override
  DateTime? modified(String path) => _list.times[_key(path)];

  @override
  Future<void> download(String path, File to) async {
    final res = await _api.send(
      'POST',
      Uri.parse('$content/files/download'),
      headers: {
        'Dropbox-API-Arg': _arg({'path': '/$path'}),
      },
    );
    await _api.save(res, to);
  }

  @override
  Future<void> upload(File from, String path) async {
    final size = await from.length();
    final commit = {'path': '/$path', 'mode': 'overwrite', 'mute': true};
    const octets = {'Content-Type': 'application/octet-stream'};
    Map<String, dynamic> done;
    if (size < single) {
      done = await _api.json(
        'POST',
        Uri.parse('$content/files/upload'),
        headers: {...octets, 'Dropbox-API-Arg': _arg(commit)},
        file: from,
      );
    } else {
      final started = await _api.json(
        'POST',
        Uri.parse('$content/files/upload_session/start'),
        headers: {
          ...octets,
          'Dropbox-API-Arg': _arg({'close': false}),
        },
      );
      final id = started['session_id'] as String;
      for (var at = 0; at < size; at += part) {
        final n = at + part > size ? size - at : part;
        final res = await _api.send(
          'POST',
          Uri.parse('$content/files/upload_session/append_v2'),
          headers: {
            ...octets,
            'Dropbox-API-Arg': _arg({
              'cursor': {'session_id': id, 'offset': at},
              'close': at + n >= size,
            }),
          },
          file: from,
          start: at,
          length: n,
        );
        await res.drain<void>();
      }
      done = await _api.json(
        'POST',
        Uri.parse('$content/files/upload_session/finish'),
        headers: {
          ...octets,
          'Dropbox-API-Arg': _arg({
            'cursor': {'session_id': id, 'offset': size},
            'commit': commit,
          }),
        },
      );
    }
    _list.ids[_key(path)] = done['id'] as String? ?? path;
    _list.times[_key(path)] =
        DateTime.tryParse(done['server_modified'] as String? ?? '') ??
        DateTime.now();
  }

  @override
  Future<void> delete(String path) async {
    _list.ids.remove(_key(path));
    _list.times.remove(_key(path));
    try {
      await _api.json(
        'POST',
        Uri.parse('$rpc/files/delete_v2'),
        body: {'path': '/$path'},
      );
    } on CloudHttpException catch (e) {
      if (!(e.status == 409 && e.body.contains('not_found'))) rethrow;
    }
  }

  @override
  Future<String?> read(String path) => _readVia(this, path);

  @override
  Future<void> write(String path, String text) => _writeVia(this, path, text);
}

Future<String?> _readVia(SyncRemote remote, String path) async {
  if (!remote.has(path)) return null;
  final tmp = await Directory.systemTemp.createTemp('orbit_sync');
  try {
    final f = File('${tmp.path}/file');
    await remote.download(path, f);
    return await f.readAsString();
  } finally {
    await tmp.delete(recursive: true);
  }
}

Future<void> _writeVia(SyncRemote remote, String path, String text) async {
  final tmp = await Directory.systemTemp.createTemp('orbit_sync');
  try {
    final f = File('${tmp.path}/file');
    await f.writeAsString(text);
    await remote.upload(f, path);
  } finally {
    await tmp.delete(recursive: true);
  }
}
