import 'package:canvasguides/canvasguides.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises ruler step selection and label formatting.
void main() {
  group('RulerScale', () {
    test('chooses stable decimal intervals', () {
      check(RulerScale.niceStep(0.12)).equals(0.2);
      check(RulerScale.niceStep(2.1)).equals(5);
      check(RulerScale.niceStep(90)).equals(100);
    });

    test('formats small values without trailing zeroes', () {
      check(RulerScale.format(1.5, 0.1)).equals('1.5');
      check(RulerScale.format(-0.00000001, 0.1)).equals('0');
      check(RulerScale.format(20, 5)).equals('20');
    });

    test('uses more minor divisions only for roomy major intervals', () {
      check(RulerScale.subdivisions(80)).equals(5);
      check(RulerScale.subdivisions(100)).equals(10);
    });
  });
}
