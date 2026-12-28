import 'dart:convert';
import 'dart:typed_data';

/// Reads the files of a tar stream whose path passes [want], skipping the rest
/// without holding them in memory.
Stream<(String path, Uint8List bytes)> readTar(
  Stream<List<int>> source,
  bool Function(String path) want,
) async* {
  final header = BytesBuilder();
  BytesBuilder? body;
  var bodyLeft = 0; // Bytes of the current entry still to come.
  var padLeft = 0; // Zero padding after it.
  var path = '';
  var type = 0;
  String? longPath;

  await for (final raw in source) {
    final chunk = raw is Uint8List ? raw : Uint8List.fromList(raw);
    var at = 0;
    while (at < chunk.length) {
      final available = chunk.length - at;
      if (bodyLeft > 0) {
        final n = available < bodyLeft ? available : bodyLeft;
        body?.add(Uint8List.sublistView(chunk, at, at + n));
        at += n;
        bodyLeft -= n;
        if (bodyLeft > 0) continue;
        final bytes = body?.takeBytes();
        body = null;
        if (bytes == null) continue;
        if (type == _gnuLongName) {
          longPath = _text(bytes);
        } else if (type == _paxHeader) {
          longPath = _paxPath(bytes) ?? longPath;
        } else {
          yield (path, bytes);
        }
        continue;
      }
      if (padLeft > 0) {
        final n = available < padLeft ? available : padLeft;
        at += n;
        padLeft -= n;
        continue;
      }
      final need = 512 - header.length;
      final n = available < need ? available : need;
      header.add(Uint8List.sublistView(chunk, at, at + n));
      at += n;
      if (header.length < 512) continue;

      final h = header.takeBytes();
      if (h.every((b) => b == 0)) return; // End of archive.
      type = h[156];
      bodyLeft = _size(h);
      padLeft = (512 - bodyLeft % 512) % 512;
      if (type == _gnuLongName || type == _paxHeader) {
        body = BytesBuilder();
        continue;
      }
      path = longPath ?? _headerPath(h);
      longPath = null;
      if (path.startsWith('./')) path = path.substring(2);
      final isFile = type == 0 || type == 0x30;
      if (isFile && want(path)) {
        if (bodyLeft == 0) {
          yield (path, Uint8List(0));
        } else {
          body = BytesBuilder();
        }
      }
    }
  }
  if (bodyLeft > 0 || header.isNotEmpty) {
    throw const FormatException('The package archive ended early.');
  }
}

const _gnuLongName = 0x4C; // 'L'
const _paxHeader = 0x78; // 'x'

String _text(Uint8List b) {
  final end = b.indexOf(0);
  return utf8.decode(end < 0 ? b : b.sublist(0, end), allowMalformed: true);
}

String _headerPath(Uint8List h) {
  final name = _text(h.sublist(0, 100));
  final isUstar =
      ascii.decode(h.sublist(257, 262), allowInvalid: true) == 'ustar';
  // GNU archives write "ustar " and keep other data in the prefix field.
  final prefix = isUstar && h[262] == 0 ? _text(h.sublist(345, 500)) : '';
  return prefix.isEmpty ? name : '$prefix/$name';
}

int _size(Uint8List h) {
  final size = int.tryParse(_text(h.sublist(124, 136)).trim(), radix: 8);
  if (size == null) throw const FormatException('Unreadable package archive.');
  return size;
}

String? _paxPath(Uint8List bytes) {
  for (final line in utf8.decode(bytes, allowMalformed: true).split('\n')) {
    final at = line.indexOf(' path=');
    if (at > 0) return line.substring(at + 6);
  }
  return null;
}
