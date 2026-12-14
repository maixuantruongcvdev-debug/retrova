import 'dart:io';

abstract class SyncRemote {
  Future<void> open();

  bool has(String path);

  DateTime? modified(String path);

  Future<void> download(String path, File to);
  Future<void> upload(File from, String path);
  Future<void> delete(String path);

  Future<String?> read(String path);
  Future<void> write(String path, String text);
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;

  @override
  String toString() => message;
}

class FolderRemote implements SyncRemote {
  FolderRemote(this.root);

  final Directory root;

  File _file(String path) => File('${root.path}/$path');

  @override
  Future<void> open() async {
    for (final d in ['games', 'saves', 'states', 'artwork']) {
      await Directory('${root.path}/$d').create(recursive: true);
    }
  }

  @override
  bool has(String path) => _file(path).existsSync();

  @override
  DateTime? modified(String path) =>
      has(path) ? _file(path).lastModifiedSync() : null;

  @override
  Future<void> download(String path, File to) => _file(path).copy(to.path);

  @override
  Future<void> upload(File from, String path) => from.copy(_file(path).path);

  @override
  Future<void> delete(String path) async {
    if (has(path)) await _file(path).delete();
  }

  @override
  Future<String?> read(String path) async =>
      has(path) ? await _file(path).readAsString() : null;

  @override
  Future<void> write(String path, String text) =>
      _file(path).writeAsString(text);
}
