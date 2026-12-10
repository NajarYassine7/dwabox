import 'package:dwabox/core/ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newRemoteId returns a 20-character lowercase identifier', () {
    final id = newRemoteId();

    expect(id.length, 20);
    expect(RegExp(r'^[0-9a-z]{20}$').hasMatch(id), isTrue);
  });

  test('newRemoteId does not repeat values', () {
    final ids = {for (var i = 0; i < 200; i++) newRemoteId()};

    expect(ids.length, 200);
  });

  test('newJoinCode returns six unambiguous uppercase characters', () {
    // The alphabet excludes I, O, 0 and 1 so a code read aloud or written on
    // paper cannot be confused.
    for (var i = 0; i < 100; i++) {
      final code = newJoinCode();
      expect(code.length, 6);
      expect(RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(code), isTrue);
    }
  });
}
