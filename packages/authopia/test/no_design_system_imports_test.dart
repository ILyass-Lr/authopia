import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The library must stay headless: only the app's skin may use Material or
/// Cupertino, whether from the framework (`package:flutter/material.dart`,
/// deprecated since Flutter 3.47) or from the `material_ui` and
/// `cupertino_ui` packages.
void main() {
  const forbiddenImports = [
    'package:flutter/material.dart',
    'package:flutter/cupertino.dart',
    'package:material_ui/',
    'package:cupertino_ui/',
  ];

  test('lib/ never imports a design system', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) {
          final source = f.readAsStringSync();
          return forbiddenImports.any(source.contains);
        })
        .map((f) => f.path)
        .toList();

    expect(offenders, isEmpty);
  });

  test('pubspec never depends on a design system outside dev_dependencies', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final dependencies =
        RegExp(
          r'^dependencies:\n((?:[ \t]+.*\n|\n)*)',
          multiLine: true,
        ).firstMatch(pubspec)?.group(1) ??
        '';
    expect(dependencies, isNot(contains('material_ui')));
    expect(dependencies, isNot(contains('cupertino_ui')));
  });
}
