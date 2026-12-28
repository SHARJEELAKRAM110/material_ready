import 'dart:io';

Stream<List<int>> gunzip(Stream<List<int>> source) =>
    source.transform(gzip.decoder);
