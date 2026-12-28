import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Uses the browser's own decompressor, which is far faster than one in Dart.
Stream<List<int>> gunzip(Stream<List<int>> source) async* {
  final gzip = web.DecompressionStream('gzip');
  final writer = gzip.writable.getWriter();
  final reader = gzip.readable.getReader() as web.ReadableStreamDefaultReader;

  Future<void> feed() async {
    try {
      await for (final chunk in source) {
        final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
        await writer.write(bytes.toJS).toDart;
      }
      await writer.close().toDart;
    } catch (e) {
      // Makes the pending read below fail too, so the caller sees the error.
      unawaited(writer.abort('$e'.toJS).toDart.catchError((_) => null));
    }
  }

  unawaited(feed());
  try {
    while (true) {
      final part = await reader.read().toDart;
      if (part.done) return;
      yield (part.value! as JSUint8Array).toDart;
    }
  } finally {
    unawaited(reader.cancel().toDart.catchError((_) => null));
  }
}
