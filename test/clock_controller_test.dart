import 'dart:async';

import 'package:bigblackclock/brightness/brightness.dart';
import 'package:bigblackclock/clock_controller.dart';
import 'package:bigblackclock/platform/clock_platform.dart';
import 'package:bigblackclock/settings/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlatform implements ClockPlatform {
  _FakePlatform(this._capabilities);

  final Capabilities _capabilities;
  final ambientReadings = StreamController<double>.broadcast();
  final screenReadings = StreamController<double>.broadcast();
  final tiltReadings = StreamController<Tilt>.broadcast();
  final notificationIcons = StreamController<List<Uint8List>>.broadcast();

  bool access = false;

  /// How many times the system's notification access page was opened.
  var accessPagesOpened = 0;

  /// Every value passed to [setBrightness].
  final sent = <double?>[];

  @override
  Future<Capabilities> capabilities() async => _capabilities;

  /// How many times the light sensor has been listened to.
  var ambientListens = 0;

  @override
  Stream<double> ambient() {
    ambientListens++;
    return ambientReadings.stream;
  }

  @override
  Stream<double> screenBrightness() => screenReadings.stream;

  @override
  Stream<Tilt> tilt() => tiltReadings.stream;

  @override
  Stream<DateTime?> nextAlarm() => const Stream.empty();

  @override
  Stream<Battery> battery() => const Stream.empty();

  @override
  Future<bool> notificationAccess() async => access;

  @override
  Future<void> openNotificationAccess() async => accessPagesOpened++;

  @override
  Stream<List<Uint8List>> notifications() => notificationIcons.stream;

  @override
  Future<void> setBrightness(double? level) async => sent.add(level);

  @override
  Future<String?> appVersion() async => null;

  @override
  Future<void> openUrl(String url) async {}

  @override
  Future<String?> loadSettings() async => null;

  @override
  Future<void> saveSettings(String encoded) async {}
}

void main() {
  // testWidgets for its fake timers; no widgets are built.
  testWidgets('with a light sensor, auto mode sets the backlight from the room', (tester) async {
    final p = _FakePlatform(const Capabilities(ambientLight: true));
    final c = ClockController(platform: p, settings: const Settings());
    await c.start();
    p.ambientReadings.add(brightAmbient);
    await tester.pump();
    expect(c.level, 1);
    expect(p.sent, [1.0]);
    c.dispose();
  });

  testWidgets('with the system in charge, auto mode hands the backlight back and shows its level', (tester) async {
    final p = _FakePlatform(const Capabilities(systemBrightness: true));
    final c = ClockController(platform: p, settings: const Settings());
    await c.start();
    expect(c.autoOn, isTrue);
    p.screenReadings.add(splitLevel(0.7).backlight);
    await tester.pump();
    expect(c.level, closeTo(0.7, 1e-9));
    expect(c.split.scrim, 0);
    expect(p.sent, [null]);

    // The system moves the brightness; the app follows without writing it.
    p.screenReadings.add(splitLevel(0.5).backlight);
    await tester.pump();
    expect(c.level, closeTo(0.5, 1e-9));
    expect(p.sent, [null]);

    // Turning auto off starts manual mode where the system left it.
    c.setAutoBrightness(false);
    await tester.pump(const Duration(seconds: 1));
    expect(c.level, closeTo(0.5, 1e-9));
    expect(p.sent.last, closeTo(splitLevel(0.5).backlight, 1e-9));
    c.dispose();
  });

  testWidgets('manual mode below the knee dims with the scrim', (tester) async {
    final p = _FakePlatform(const Capabilities(systemBrightness: true));
    final c = ClockController(platform: p, settings: const Settings(autoBrightness: false, manualLevel: 0.1));
    await c.start();
    expect(p.sent, [backlightFloor]);
    expect(c.split.scrim, greaterThan(0));
    c.dispose();
  });

  testWidgets('the tilt picks the orientation, afresh after a pause', (tester) async {
    final p = _FakePlatform(const Capabilities(tilt: true));
    final c = ClockController(platform: p, settings: const Settings());
    await c.start();
    expect(c.orientation, isNull);
    p.tiltReadings.add((x: 1, y: 0));
    await tester.pump();
    expect(c.orientation, DeviceOrientation.landscapeLeft);

    c.stop();
    await c.start();
    expect(c.orientation, isNull);
    p.tiltReadings.add((x: 0, y: -1));
    await tester.pump();
    expect(c.orientation, DeviceOrientation.portraitUp);
    c.dispose();
  });

  testWidgets('notification icons need access, and show only while visible and turned on', (tester) async {
    final p = _FakePlatform(const Capabilities(notifications: true));
    final c = ClockController(platform: p, settings: const Settings());
    await c.start();
    expect(c.notifications, isNull);

    // No access yet: turning them on opens the system page instead.
    c.setShowNotifications(true);
    expect(p.accessPagesOpened, 1);
    expect(c.notifications, isNull);
    expect(p.notificationIcons.hasListener, isFalse);

    // Access given in the system's settings, then back to the app.
    p.access = true;
    c.stop();
    await c.start();
    expect(c.notifications, isEmpty);
    final icon = Uint8List.fromList([1, 2, 3]);
    p.notificationIcons.add([icon]);
    await tester.pump();
    expect(c.notifications, [icon]);

    c.stop();
    expect(p.notificationIcons.hasListener, isFalse);
    await c.start();
    c.setShowNotifications(false);
    expect(c.notifications, isNull);
    expect(p.notificationIcons.hasListener, isFalse);
    expect(p.accessPagesOpened, 1);
    c.dispose();
  });

  testWidgets('a pause and resume while starting leaves one set of listeners', (tester) async {
    final p = _FakePlatform(const Capabilities(ambientLight: true));
    final c = ClockController(platform: p, settings: const Settings());
    final first = c.start();
    c.stop();
    await Future.wait([first, c.start()]);
    expect(p.ambientListens, 1);
    c.dispose();
  });
}
