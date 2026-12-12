import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Turns accelerometer readings (see ClockPlatform.tilt) into the orientation
/// to show, so the clock follows the phone with rotation lock on.
class TiltFilter {
  TiltFilter({this.steady = 2});

  /// Readings in a row that must agree before the orientation changes, so a
  /// knock on the nightstand does not turn the clock.
  final int steady;

  DeviceOrientation? _value;
  DeviceOrientation? _pending;
  int _seen = 0;

  /// Null until a reading has shown which way is up.
  DeviceOrientation? get value => _value;

  /// Feeds one reading and returns the orientation to show. The first clear
  /// reading is taken at once.
  DeviceOrientation? add(double x, double y) {
    final seen = orientationOf(x, y);
    if (seen == null || seen == _value) {
      _pending = null;
      return _value;
    }
    if (_value == null) return _value = seen;
    if (seen != _pending) {
      _pending = seen;
      _seen = 0;
    }
    if (++_seen >= steady) {
      _value = seen;
      _pending = null;
    }
    return _value;
  }

  void reset() {
    _value = null;
    _pending = null;
  }
}

/// The orientation the phone is clearly held in, or null while it lies flat,
/// stands on its head or leans near the diagonal between two orientations.
DeviceOrientation? orientationOf(double x, double y) {
  // Within about 30 degrees of flat there is no clear up.
  if (x * x + y * y < 0.25) return null;
  // 0 degrees is upright; 90 has the top edge on the right.
  final angle = math.atan2(x, -y) * 180 / math.pi;
  for (final (orientation, upright) in _uprightAngles) {
    if ((angle - upright).abs() <= 35) return orientation;
  }
  return null;
}

/// Flutter's landscapeLeft is iOS's interface orientation of that name: the
/// phone turned clockwise, its top edge on the right. Upside-down portrait is
/// left out, as on iPhone.
const _uprightAngles = [
  (DeviceOrientation.portraitUp, 0.0),
  (DeviceOrientation.landscapeLeft, 90.0),
  (DeviceOrientation.landscapeRight, -90.0),
];
