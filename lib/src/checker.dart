import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pub_semver/pub_semver.dart';

import 'gunzip_io.dart' if (dart.library.js_interop) 'gunzip_web.dart';
import 'pubspec_parser.dart';
import 'tar_reader.dart';

enum Status {
  /// Imports material_ui or cupertino_ui and neither old library.
  moved,

  /// Imports no design library at all.
  notAffected,

  /// Still imports package:flutter/material.dart or cupertino.dart.
  notReady,

  /// Couldn't be checked.
  unknown,
}

class PackageResult {
  const PackageResult(
    this.name,
    this.status, {
    this.version,
    this.oldFiles = 0,
    this.usesOldMaterial = false,
    this.usesOldCupertino = false,
    this.blockedBy,
    this.preRelease,
    this.reason,
  });

  final String name;
  final Status status;

  /// The latest stable version on pub.dev, which is the one checked.
  final String? version;
  final int oldFiles;
  final bool usesOldMaterial;
  final bool usesOldCupertino;

  /// The pubspec's constraint, when it doesn't allow [version].
  final String? blockedBy;

  /// A newer pre-release that depends on the new libraries.
  final String? preRelease;

  /// Why the status is [Status.unknown].
  final String? reason;

  bool get isReady => status == Status.moved || status == Status.notAffected;

  String get finding {
    final libraries = switch ((usesOldMaterial, usesOldCupertino)) {
      (true, true) => 'Material and Cupertino libraries',
      (false, true) => 'Cupertino library',
      _ => 'Material library',
    };
    return oldFiles == 1
        ? '1 file imports the old $libraries'
        : '$oldFiles files import the old $libraries';
  }
}

class Report {
  const Report(this.packages);

  final List<PackageResult> packages;

  int get ready => packages.where((p) => p.isReady).length;

  /// Never rounds up to 100 while a package is left.
  int get percent {
    if (ready == packages.length) return 100;
    final rounded = (ready * 100 / packages.length).round();
    return rounded > 99 ? 99 : rounded;
  }

  List<PackageResult> withStatus(Status s) =>
      packages.where((p) => p.status == s).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  int get needUpdate =>
      packages.where((p) => p.isReady && p.blockedBy != null).length;
}

final _oldImport = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:flutter/(material|cupertino)\.dart''',
  multiLine: true,
);
final _newImport = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:(?:material_ui|cupertino_ui)/''',
  multiLine: true,
);

/// Checks packages against pub.dev.
class Checker {
  Checker(this._client, {this.timeout = const Duration(seconds: 60)});

  final http.Client _client;
  final Duration timeout;
  final _cache = <String, Future<PackageResult>>{};

  /// Checks [deps] a few at a time, calling [onProgress] after each one.
  Future<Report> checkAll(
    List<Dependency> deps, {
    void Function(int done)? onProgress,
  }) async {
    final results = List<PackageResult?>.filled(deps.length, null);
    var next = 0;
    var done = 0;
    Future<void> worker() async {
      while (next < deps.length) {
        final i = next++;
        results[i] = await check(deps[i]);
        onProgress?.call(++done);
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) worker()]);
    return Report(results.cast<PackageResult>());
  }

  Future<PackageResult> check(Dependency dep) async {
    if (dep.uncheckable case final reason?) {
      return PackageResult(dep.name, Status.unknown, reason: reason);
    }
    final key = '${dep.name} ${dep.constraint}';
    final result = await (_cache[key] ??= _guarded(dep));
    // Leave failures out of the cache so that checking again retries them.
    if (result.status == Status.unknown) _cache.remove(key);
    return result;
  }

  Future<PackageResult> _guarded(Dependency dep) async {
    try {
      return await _check(dep).timeout(timeout);
    } on _NotFound {
      return PackageResult(
        dep.name,
        Status.unknown,
        reason: 'We couldn’t find it on pub.dev.',
      );
    } catch (_) {
      return PackageResult(
        dep.name,
        Status.unknown,
        reason: 'We couldn’t download it. Check your connection and try again.',
      );
    }
  }

  Future<PackageResult> _check(Dependency dep) async {
    final response = await _client.get(
      Uri.https('pub.dev', '/api/packages/${dep.name}'),
    );
    if (response.statusCode == 404) throw _NotFound();
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}');
    }
    final info = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final latest = info['latest'] as Map;
    final version = latest['version'] as String;
    final deps = _dependencies(latest);
    final blockedBy = _allows(dep.constraint, version) ? null : dep.constraint;

    // The new libraries import the old ones for their compatibility bridge.
    if (dep.name == 'material_ui' || dep.name == 'cupertino_ui') {
      return PackageResult(
        dep.name,
        Status.moved,
        version: version,
        blockedBy: blockedBy,
      );
    }
    // Without a Flutter dependency a package can't import Flutter's libraries.
    if (!deps.containsKey('flutter')) {
      return PackageResult(
        dep.name,
        Status.notAffected,
        version: version,
        blockedBy: blockedBy,
      );
    }

    final scan = await _scan(Uri.parse(latest['archive_url'] as String));
    return PackageResult(
      dep.name,
      scan.oldFiles > 0
          ? Status.notReady
          : scan.usesNew
          ? Status.moved
          : Status.notAffected,
      version: version,
      oldFiles: scan.oldFiles,
      usesOldMaterial: scan.material,
      usesOldCupertino: scan.cupertino,
      blockedBy: blockedBy,
      preRelease: scan.oldFiles > 0 ? _movedPreRelease(info, version) : null,
    );
  }

  Future<({int oldFiles, bool material, bool cupertino, bool usesNew})> _scan(
    Uri archive,
  ) async {
    final response = await _client.send(http.Request('GET', archive));
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}');
    }
    var oldFiles = 0;
    var material = false, cupertino = false, usesNew = false;
    final files = readTar(
      gunzip(response.stream),
      (path) => path.startsWith('lib/') && path.endsWith('.dart'),
    );
    await for (final (_, bytes) in files) {
      final code = utf8.decode(bytes, allowMalformed: true);
      final old = {for (final m in _oldImport.allMatches(code)) m[1]};
      if (old.isNotEmpty) oldFiles++;
      material |= old.contains('material');
      cupertino |= old.contains('cupertino');
      usesNew = usesNew || _newImport.hasMatch(code);
    }
    return (
      oldFiles: oldFiles,
      material: material,
      cupertino: cupertino,
      usesNew: usesNew,
    );
  }
}

class _NotFound implements Exception {}

Map _dependencies(Map version) =>
    (version['pubspec'] as Map)['dependencies'] as Map? ?? const {};

bool _allows(String constraint, String version) {
  try {
    return VersionConstraint.parse(constraint).allows(Version.parse(version));
  } on FormatException {
    return true;
  }
}

String? _movedPreRelease(Map info, String latest) {
  final stable = Version.parse(latest);
  Version? best;
  for (final v in (info['versions'] as List? ?? const []).cast<Map>()) {
    final version = Version.parse(v['version'] as String);
    final deps = _dependencies(v);
    if (version > stable &&
        (best == null || version > best) &&
        (deps.containsKey('material_ui') || deps.containsKey('cupertino_ui'))) {
      best = version;
    }
  }
  return best?.toString();
}
