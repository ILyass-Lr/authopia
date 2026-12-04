import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The library must stay headless: only the app's skin may use Material or
/// Cupertino.
void main() {
  test('lib/ never imports material or cupertino', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) {
          final source = f.readAsStringSync();
          return source.contains('package:flutter/material.dart') ||
              source.contains('package:flutter/cupertino.dart');
        })
        .map((f) => f.path)
        .toList();

    expect(offenders, isEmpty);
  });
}
