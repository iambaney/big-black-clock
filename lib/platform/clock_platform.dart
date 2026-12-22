import 'package:flutter/services.dart';

/// What the current platform can do. A platform with no native side reports
/// nothing available, and the app treats that as an ordinary state.
class Capabilities {
  const Capabilities({
    this.ambientLight = false,
    this.nextAlarm = false,
    this.battery = false,
    this.systemBrightness = false,
    this.tilt = false,
    this.notifications = false,
  });

  final bool ambientLight;
  final bool nextAlarm;
  final bool battery;

  /// The system's own automatic brightness follows the room and the app can
  /// read the result (iOS, which gives apps no light reading).
  final bool systemBrightness;

  /// The accelerometer can tell which way up the phone is, so the clock can
  /// follow it even with rotation lock on (iOS; on Android the activity
  /// already does).
  final bool tilt;

  /// The app can be given access to the notifications and mirror their icons
  /// (Android; iOS does not let apps read other apps' notifications).
  final bool notifications;
}

/// `charging` means a charger is connected, even when the battery is full or
/// held below full to protect it, as the status bar's bolt shows it.
typedef Battery = ({int percent, bool charging});

/// Gravity along the phone's own x (right edge) and y (top edge) axes, in g.
/// Upright in portrait it reads about (0, -1); lying flat, about (0, 0).
typedef Tilt = ({double x, double y});

/// Everything the clock needs from the operating system.
abstract interface class ClockPlatform {
  Future<Capabilities> capabilities();

  /// Ambient light normalized to 0..1 on a log scale (0 is darkness, 1 is
  /// daylight). The platform does the normalizing, so the curve does not
  /// depend on one sensor's units.
  Stream<double> ambient();

  /// The next alarm clock set on the device, re-sent whenever it changes;
  /// null when there is none.
  Stream<DateTime?> nextAlarm();

  /// The battery, sent at once and again whenever the percentage or the
  /// charger changes.
  Stream<Battery> battery();

  /// The screen's brightness, 0..1, as the system's automatic brightness
  /// leaves it: sent at once and again whenever it changes.
  Stream<double> screenBrightness();

  /// The accelerometer, a few readings a second.
  Stream<Tilt> tilt();

  /// Whether the user has given this app notification access.
  Future<bool> notificationAccess();

  /// Opens the system page where notification access is given.
  Future<void> openNotificationAccess();

  /// The small icons of the notifications that alerted, one per app, newest
  /// first and at most five, as PNG images whose alpha is the icon. Sent at
  /// once and again whenever they change. Needs notification access.
  Stream<List<Uint8List>> notifications();

  /// Sets this app's brightness, 0..1; null hands control back to the
  /// system.
  Future<void> setBrightness(double? level);

  /// This build's version name, such as "1.0.0"; null if unknown.
  Future<String?> appVersion();

  /// Opens [url] in the browser, if there is one.
  Future<void> openUrl(String url);

  /// The settings as [saveSettings] last stored them; null if never saved.
  Future<String?> loadSettings();

  /// Stores the encoded settings in this app's private storage.
  Future<void> saveSettings(String encoded);
}

/// [ClockPlatform] over the channels implemented in
/// android/app/src/main/kotlin/zip/iambaney/bigblackclock/ClockBridge.kt and
/// ios/Runner/ClockBridge.swift.
class ChannelClockPlatform implements ClockPlatform {
  static const _prefix = 'zip.iambaney.bigblackclock';
  static const _methods = MethodChannel('$_prefix/platform');
  static const _ambient = EventChannel('$_prefix/ambient');
  static const _alarm = EventChannel('$_prefix/alarm');
  static const _battery = EventChannel('$_prefix/battery');
  static const _screen = EventChannel('$_prefix/screen');
  static const _tilt = EventChannel('$_prefix/tilt');
  static const _notifications = EventChannel('$_prefix/notifications');

  @override
  Future<Capabilities> capabilities() async {
    try {
      final caps = await _methods.invokeMapMethod<String, bool>('capabilities') ?? {};
      return Capabilities(
        ambientLight: caps['ambientLight'] ?? false,
        nextAlarm: caps['nextAlarm'] ?? false,
        battery: caps['battery'] ?? false,
        systemBrightness: caps['systemBrightness'] ?? false,
        tilt: caps['tilt'] ?? false,
        notifications: caps['notifications'] ?? false,
      );
    } on MissingPluginException {
      return const Capabilities();
    }
  }

  @override
  Stream<double> ambient() => _ambient.receiveBroadcastStream().map((v) => (v as num).toDouble());

  @override
  Stream<DateTime?> nextAlarm() => _alarm
      .receiveBroadcastStream()
      .map((ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int));

  @override
  Stream<Battery> battery() => _battery.receiveBroadcastStream().map((v) {
        final m = v as Map;
        return (percent: m['percent'] as int, charging: m['charging'] as bool);
      });

  @override
  Stream<double> screenBrightness() => _screen.receiveBroadcastStream().map((v) => (v as num).toDouble());

  @override
  Stream<Tilt> tilt() => _tilt.receiveBroadcastStream().map((v) {
        final g = v as List;
        return (x: (g[0] as num).toDouble(), y: (g[1] as num).toDouble());
      });

  @override
  Future<bool> notificationAccess() async {
    try {
      return await _methods.invokeMethod<bool>('notificationAccess') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> openNotificationAccess() async {
    try {
      await _methods.invokeMethod<void>('openNotificationAccess');
    } on MissingPluginException {
      // No native side on this platform.
    }
  }

  @override
  Stream<List<Uint8List>> notifications() =>
      _notifications.receiveBroadcastStream().map((v) => [for (final png in v as List) png as Uint8List]);

  @override
  Future<void> setBrightness(double? level) async {
    try {
      await _methods.invokeMethod<void>('setBrightness', level);
    } on MissingPluginException {
      // No native side on this platform; the scrim still dims.
    }
  }

  @override
  Future<String?> appVersion() async {
    try {
      return await _methods.invokeMethod<String>('appVersion');
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> openUrl(String url) async {
    try {
      await _methods.invokeMethod<void>('openUrl', url);
    } on MissingPluginException {
      // No native side on this platform.
    }
  }

  @override
  Future<String?> loadSettings() async {
    try {
      return await _methods.invokeMethod<String>('loadSettings');
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> saveSettings(String encoded) async {
    try {
      await _methods.invokeMethod<void>('saveSettings', encoded);
    } on MissingPluginException {
      // No native side on this platform; settings last until the app closes.
    }
  }
}
