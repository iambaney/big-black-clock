import 'dart:math' as math;

import 'package:bigblackclock/settings/controls.dart';
import 'package:bigblackclock/settings/settings.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults are red on black with auto brightness', () {
    const s = Settings();
    expect(s.clockColor.toColor(), const Color(0xFFFF0000));
    expect(
      [s.autoBrightness, s.showSeconds, s.showDate, s.showAlarm, s.showBattery, s.use24h],
      [true, false, true, true, true, null],
    );
    expect(s.portraitPosition, 1 / 6, reason: 'top third');
    expect([s.lineOnTop, s.showNotifications], [false, false]);
  });

  test('settings survive encoding, including hue on a color turned to black', () {
    final s = Settings.decode(const Settings(
      clockColor: HSVColor.fromAHSV(1, 210, 0.5, 0),
      showSeconds: true,
      use24h: true,
      manualLevel: 0.05,
      showBattery: false,
      portraitPosition: 0.9,
      lineOnTop: true,
      showNotifications: true,
    ).encode());
    expect([s.clockColor.hue, s.clockColor.saturation, s.clockColor.value], [210, 0.5, 0]);
    expect([s.showSeconds, s.use24h, s.manualLevel, s.showBattery, s.portraitPosition], [true, true, 0.05, false, 0.9]);
    expect([s.lineOnTop, s.showNotifications], [true, true]);
  });

  test('missing or unreadable settings fall back to the defaults', () {
    for (final encoded in [
      null,
      '',
      'nonsense',
      '[1, 2]',
      '{"clockColor": "red", "showDate": 3, "manualLevel": "x", "portraitPosition": "low"}',
    ]) {
      final s = Settings.decode(encoded);
      expect(
        [s.clockColor, s.showDate, s.manualLevel, s.use24h, s.portraitPosition],
        [const Settings().clockColor, true, 0.5, null, 1 / 6],
        reason: '$encoded',
      );
    }
  });

  test('settings saved before the position existed keep the face in the top third', () {
    expect(Settings.decode('{"showDate": false}').portraitPosition, 1 / 6);
  });

  group('panel colors', () {
    const red = HSVColor.fromAHSV(1, 0, 1, 1);
    const black = HSVColor.fromAHSV(1, 0, 0, 0);

    const white = HSVColor.fromAHSV(1, 0, 0, 1);

    test('black, faintly tinted by the clock color', () {
      expect(panelColors(black).bg, const Color(0xFF000000));
      final bg = panelColors(red).bg;
      expect([bg.r, bg.g, bg.b], [closeTo(0.08, 1e-6), 0, 0]);
    });

    test('text stays readable whatever the clock color', () {
      double contrastRatio(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      for (final clock in [red, black, white, red.withValue(0.3)]) {
        final p = panelColors(clock);
        expect(contrastRatio(p.fg, p.bg), greaterThanOrEqualTo(3), reason: '$clock');
      }
    });
  });
}
