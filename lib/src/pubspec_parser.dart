import 'package:yaml/yaml.dart';

/// A package listed under `dependencies:` in a pubspec.
class Dependency {
  const Dependency(this.name, {this.constraint = 'any', this.uncheckable});

  final String name;
  final String constraint;

  /// Why the package can't be looked up on pub.dev, or null if it can.
  final String? uncheckable;
}

final _validName = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');

/// Reads the packages under `dependencies:`. SDK packages are skipped.
///
/// Throws a [FormatException] with a message meant for the user.
List<Dependency> parsePubspec(String source) {
  if (source.trim().isEmpty) {
    throw const FormatException('Paste your pubspec.yaml first.');
  }
  final Object? doc;
  try {
    doc = loadYaml(source);
  } on YamlException catch (e) {
    final line = e.span?.start.line;
    throw FormatException(
      'This isn’t valid YAML${line == null ? '' : ' (line ${line + 1})'}. '
      'Check the indentation, then try again.',
    );
  }
  final deps = doc is YamlMap ? doc['dependencies'] : null;
  if (deps is! YamlMap) {
    throw const FormatException(
      'No “dependencies:” section found. Paste the whole pubspec.yaml.',
    );
  }

  final result = <Dependency>[];
  for (final MapEntry(:key, :value) in deps.entries) {
    final name = '$key';
    if (!_validName.hasMatch(name)) {
      throw FormatException('“$name” isn’t a valid package name.');
    }
    if (value is! YamlMap) {
      result.add(Dependency(name, constraint: '${value ?? 'any'}'));
      continue;
    }
    if (value.containsKey('sdk')) continue;
    final constraint = '${value['version'] ?? 'any'}';
    result.add(
      Dependency(
        name,
        constraint: constraint,
        uncheckable: switch (value) {
          _ when value.containsKey('git') =>
            'It comes from a Git repository, so we can’t read it.',
          _ when value.containsKey('path') =>
            'It’s a local package, so we can’t read it.',
          _ when !_isPubDev(value['hosted']) =>
            'It comes from another package server, so we can’t read it.',
          _ => null,
        },
      ),
    );
  }
  if (result.isEmpty) {
    throw const FormatException('This pubspec has no packages to check.');
  }
  return result;
}

bool _isPubDev(Object? hosted) {
  final url = hosted is YamlMap ? hosted['url'] : hosted;
  if (url == null) return true;
  final host = Uri.tryParse('$url')?.host;
  return host == 'pub.dev' || host == 'pub.dartlang.org';
}
