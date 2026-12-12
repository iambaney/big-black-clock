import 'dart:math' as math;

import 'package:bigblackclock/platform/tilt.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gravity for a phone standing upright, turned [degrees] clockwise from
/// portrait.
(double, double) turned(double degrees) {
  final r = degrees * math.pi / 180;
  return (math.sin(r), -math.cos(r));
}

void main() {
  group('orientationOf', () {
    test('upright and turned either way', () {
      expect(orientationOf(0, -1), DeviceOrientation.portraitUp);
      expect(orientationOf(1, 0), DeviceOrientation.landscapeLeft);
      expect(orientationOf(-1, 0), DeviceOrientation.landscapeRight);
    });

    test('a lean of up to 35 degrees still counts', () {
      final (x, y) = turned(30);
      expect(orientationOf(x, y), DeviceOrientation.portraitUp);
      final (lx, ly) = turned(90 - 30);
      expect(orientationOf(lx, ly), DeviceOrientation.landscapeLeft);
    });

    test('near the diagonal, nothing is clear', () {
      final (x, y) = turned(45);
      expect(orientationOf(x, y), isNull);
    });

    test('propped back on a stand still counts', () {
      // Leaning back 45 degrees from upright.
      expect(orientationOf(0, -math.sqrt1_2), DeviceOrientation.portraitUp);
    });

    test('lying flat or upside down, nothing is clear', () {
      expect(orientationOf(0, 0), isNull);
      expect(orientationOf(0.2, -0.3), isNull);
      expect(orientationOf(0, 1), isNull);
    });
  });

  group('TiltFilter', () {
    test('the first clear reading is taken at once', () {
      final f = TiltFilter();
      expect(f.add(0, 0), isNull);
      expect(f.add(1, 0), DeviceOrientation.landscapeLeft);
    });

    test('a single knock does not turn the clock', () {
      final f = TiltFilter()..add(1, 0);
      expect(f.add(0, -1), DeviceOrientation.landscapeLeft);
      expect(f.add(1, 0), DeviceOrientation.landscapeLeft);
      expect(f.add(0, -1), DeviceOrientation.landscapeLeft);
    });

    test('a steady turn does', () {
      final f = TiltFilter()..add(1, 0);
      f.add(0, -1);
      expect(f.add(0, -1), DeviceOrientation.portraitUp);
    });

    test('lying flat keeps the last orientation', () {
      final f = TiltFilter()..add(-1, 0);
      for (var i = 0; i < 5; i++) {
        expect(f.add(0, 0.05), DeviceOrientation.landscapeRight);
      }
    });

    test('reset forgets the orientation', () {
      final f = TiltFilter()..add(1, 0);
      f.reset();
      expect(f.value, isNull);
      expect(f.add(0, -1), DeviceOrientation.portraitUp);
    });
  });
}
