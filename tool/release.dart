// Release tooling for the Authopia packages, which are versioned in
// lockstep: one version, one tag (`v<version>`), every package.
//
//   dart run tool/release.dart check [--tag v0.1.0]   (--tag: about to release)
//   dart run tool/release.dart bump 0.2.0
//   dart run tool/release.dart notes
//
// See RELEASING.md.

import 'dart:io';

/// The released packages, in dependency order.
const _packages = [
  'authopia_core',
  'authopia',
  'authopia_dio',
  'authopia_testing',
];

final _semver = RegExp(
  r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z.-]+))?$',
);
final _versionLine = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true);
final _heading = RegExp(r'^## (.+)$', multiLine: true);

void main(List<String> args) {
  final problems = switch (args) {
    ['check'] => _check(),
    ['check', '--tag', final tag] => _check(tag: tag),
    ['bump', final version] => _bump(version),
    ['notes'] => _notes(),
    _ => [
      'Usage: dart run tool/release.dart check [--tag vX.Y.Z] | bump X.Y.Z | notes',
    ],
  };
  if (problems.isNotEmpty) {
    stderr.writeln(problems.map((p) => '✗ $p').join('\n'));
    exit(1);
  }
}

File _pubspec(String package) => File('packages/$package/pubspec.yaml');
File _changelog(String package) => File('packages/$package/CHANGELOG.md');

String? _versionOf(String package) =>
    _versionLine.firstMatch(_pubspec(package).readAsStringSync())?[1];

List<String> _check({String? tag}) {
  final problems = <String>[];
  final versions = {for (final p in _packages) p: _versionOf(p)};
  final distinct = versions.values.toSet();
  if (distinct.length != 1) {
    problems.add('Packages are not in lockstep: $versions');
  }
  final version = distinct.first;
  if (version == null || !_semver.hasMatch(version)) {
    problems.add('"$version" is not a semantic version.');
  }
  for (final package in _packages) {
    final pubspec = _pubspec(package).readAsStringSync();
    // GitHub releases: siblings come from the same checkout, by path.
    final hosted = RegExp(
      r'^\s+(authopia\w*):\s*\^',
      multiLine: true,
    ).allMatches(pubspec).map((m) => m[1]);
    if (hosted.isNotEmpty) {
      problems.add(
        '$package depends on ${hosted.join(', ')} by version; use '
        '`path: ../<package>` while releasing from GitHub.',
      );
    }
    // Between releases, entries collect under "## Unreleased"; a release
    // (--tag) needs them versioned.
    final first = _heading.firstMatch(_changelog(package).readAsStringSync());
    final heading = first?[1] ?? '';
    final released = heading.startsWith('$version ');
    final unreleased = heading == 'Unreleased';
    if (!(released || (unreleased && tag == null))) {
      problems.add(
        '$package/CHANGELOG.md must start with "## $version - <date>"'
        '${tag == null ? ' or "## Unreleased"' : ''}, found "## $heading".'
        '${unreleased ? ' Run `dart run tool/release.dart bump <version>`.' : ''}',
      );
    }
  }
  if (tag != null && tag != 'v$version') {
    problems.add(
      'Tag $tag does not match version $version (expected v$version).',
    );
  }
  if (problems.isEmpty) {
    stdout.writeln('✓ All packages at $version.');
  }
  return problems;
}

List<String> _bump(String version) {
  if (!_semver.hasMatch(version)) {
    return ['"$version" is not a semantic version.'];
  }
  final current = _versionOf(_packages.first)!;
  if (_compare(version, current) <= 0) {
    return ['$version is not greater than the current $current.'];
  }
  final today = DateTime.now().toIso8601String().substring(0, 10);
  for (final package in _packages) {
    final pubspec = _pubspec(package);
    pubspec.writeAsStringSync(
      pubspec.readAsStringSync().replaceFirst(
        _versionLine,
        'version: $version',
      ),
    );
    final changelog = _changelog(package);
    final text = changelog.readAsStringSync();
    changelog.writeAsStringSync(
      text.contains('## Unreleased')
          ? text.replaceFirst('## Unreleased', '## $version - $today')
          : '## $version - $today\n\n'
                '- No changes; released with the other Authopia packages.\n\n'
                '$text',
    );
  }
  stdout.writeln('✓ Bumped ${_packages.join(', ')} to $version.');
  return const [];
}

List<String> _notes() {
  final version = _versionOf(_packages.first);
  for (final package in _packages) {
    final text = _changelog(package).readAsStringSync();
    final headings = _heading.allMatches(text).toList();
    if (headings.isEmpty) continue;
    final end = headings.length > 1 ? headings[1].start : text.length;
    final body = text.substring(headings.first.end, end).trim();
    stdout.writeln('### $package $version\n\n$body\n');
  }
  return const [];
}

/// Compares two semantic versions by precedence (pre-releases sort before
/// their release).
int _compare(String a, String b) {
  final x = _semver.firstMatch(a)!;
  final y = _semver.firstMatch(b)!;
  for (var i = 1; i <= 3; i++) {
    final diff = int.parse(x[i]!).compareTo(int.parse(y[i]!));
    if (diff != 0) return diff;
  }
  return switch ((x[4], y[4])) {
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
    (final p?, final q?) => p.compareTo(q),
  };
}
