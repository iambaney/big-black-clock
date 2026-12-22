import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'brightness/brightness.dart';
import 'platform/clock_platform.dart';
import 'platform/tilt.dart';
import 'settings/settings.dart';

/// The single state holder: current time, settings, next alarm, battery,
/// notification icons, ambient light, the brightness level being applied and
/// the phone's tilt.
/// Runs only between [start] and [stop], which follow the app being visible.
class ClockController extends ChangeNotifier {
  ClockController({
    required this._platform,
    required this._settings,
    DateTime Function() clock = DateTime.now,
  })  : _clock = clock,
        _now = clock();

  final ClockPlatform _platform;
  final DateTime Function() _clock;

  Settings _settings;
  Settings get settings => _settings;

  DateTime _now;
  DateTime get now => _now;

  DateTime? _nextAlarm;
  DateTime? get nextAlarm => _nextAlarm;

  Battery? _battery;
  Battery? get battery => _battery;

  bool _notificationAccess = false;

  /// Read again each time the app becomes visible, since it is given or taken
  /// away in the system's settings.
  bool get notificationAccess => _notificationAccess;

  List<Uint8List> _notifications = const [];

  /// The notification icons to show; null when they are not shown.
  List<Uint8List>? get notifications => _notificationSub == null ? null : _notifications;

  Capabilities _capabilities = const Capabilities();
  Capabilities get capabilities => _capabilities;

  String? _appVersion;
  String? get appVersion => _appVersion;

  final _ambient = AmbientFilter();
  double? _screenLevel;

  final _tilt = TiltFilter();

  /// The orientation the phone is held in, on platforms that report its tilt;
  /// null otherwise and until the first clear reading.
  DeviceOrientation? get orientation => _tilt.value;

  double _level = 0.5;

  /// The brightness level currently applied, which ramps toward the target.
  double get level => _level;
  Split get split => splitLevel(_level);

  bool get autoAvailable => _capabilities.ambientLight || _capabilities.systemBrightness;
  bool get autoOn => _settings.autoBrightness && autoAvailable;

  /// Auto mode with the system setting the backlight and the app only showing
  /// its level.
  bool get _systemAuto => autoOn && _capabilities.systemBrightness;

  bool _running = false;

  /// Counts calls to [start], so one still waiting on the platform can tell
  /// that a stop and a newer start came in meanwhile.
  int _starts = 0;
  bool _snapOnNextReading = false;
  Timer? _tick;
  Timer? _ramp;
  Timer? _save;

  /// What was last sent to [ClockPlatform.setBrightness], once [_applied].
  double? _appliedBacklight;
  bool _applied = false;
  StreamSubscription<double>? _ambientSub;
  StreamSubscription<double>? _screenSub;
  StreamSubscription<Tilt>? _tiltSub;
  StreamSubscription<DateTime?>? _alarmSub;
  StreamSubscription<Battery>? _batterySub;
  StreamSubscription<List<Uint8List>>? _notificationSub;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    final start = ++_starts;
    _capabilities = await _platform.capabilities();
    _appVersion ??= await _platform.appVersion();
    if (_capabilities.notifications) _notificationAccess = await _platform.notificationAccess();
    if (!_running || start != _starts) return;
    _tickNow();
    _snapOnNextReading = true;
    if (_capabilities.nextAlarm) {
      _alarmSub = _platform.nextAlarm().listen((t) {
        _nextAlarm = t;
        notifyListeners();
      });
    }
    if (_capabilities.battery) {
      _batterySub = _platform.battery().listen((b) {
        _battery = b;
        notifyListeners();
      });
    }
    _followNotifications();
    if (_capabilities.ambientLight) _ambientSub = _platform.ambient().listen(_onAmbient);
    if (_capabilities.systemBrightness) {
      _screenSub = _platform.screenBrightness().listen((b) {
        _screenLevel = levelForBacklight(b);
        if (_systemAuto) _snapToTarget();
      });
    }
    if (_capabilities.tilt) {
      // Read afresh, since the phone may have been turned while away.
      _tilt.reset();
      _tiltSub = _platform.tilt().listen((t) {
        final before = _tilt.value;
        if (_tilt.add(t.x, t.y) != before) notifyListeners();
      });
    }
    _snapToTarget();
  }

  void stop() {
    _running = false;
    _tick?.cancel();
    _ramp?.cancel();
    _ramp = null;
    _ambientSub?.cancel();
    _screenSub?.cancel();
    _tiltSub?.cancel();
    _alarmSub?.cancel();
    _batterySub?.cancel();
    _ambientSub = null;
    _screenSub = null;
    _tiltSub = null;
    _alarmSub = null;
    _batterySub = null;
    _followNotifications();
    _applied = false;
    _flushSave();
  }

  void update(Settings s) {
    final secondsChanged = s.showSeconds != _settings.showSeconds;
    _settings = s;
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 300), _flushSave);
    if (secondsChanged && _running) _tickNow();
    _followNotifications();
    _rampToTarget();
    notifyListeners();
  }

  /// The brightness slider moved (auto off). Applied at once, without the ramp.
  void setManualLevel(double level) {
    update(_settings.copyWith(manualLevel: level));
    _snapToTarget();
  }

  /// Turning auto off keeps the current level as the manual one, so the
  /// screen does not jump.
  void setAutoBrightness(bool on) =>
      update(_settings.copyWith(autoBrightness: on, manualLevel: on ? null : _level));

  /// Turning the icons on without notification access opens the system page
  /// that gives it; they appear when the user comes back.
  void setShowNotifications(bool on) {
    update(_settings.copyWith(showNotifications: on));
    if (on && !_notificationAccess) _platform.openNotificationAccess();
  }

  /// Listens to the notifications only while the app is visible with the
  /// icons turned on and access given.
  void _followNotifications() {
    final want = _running && _settings.showNotifications && _capabilities.notifications && _notificationAccess;
    if (want && _notificationSub == null) {
      _notificationSub = _platform.notifications().listen((icons) {
        _notifications = icons;
        notifyListeners();
      });
    } else if (!want && _notificationSub != null) {
      _notificationSub!.cancel();
      _notificationSub = null;
      _notifications = const [];
    }
  }

  void openUrl(String url) => _platform.openUrl(url);

  void _flushSave() {
    if (_save == null) return;
    _save!.cancel();
    _save = null;
    _platform.saveSettings(_settings.encode());
  }

  void _tickNow() {
    _now = _clock();
    notifyListeners();
    _tick?.cancel();
    // Wakes just after the next second or minute begins, rather than on a
    // fixed period, so the display never drifts behind the real time.
    final ms = _settings.showSeconds
        ? 1000 - _now.millisecond
        : 60000 - (_now.second * 1000 + _now.millisecond);
    _tick = Timer(Duration(milliseconds: ms + 5), _tickNow);
  }

  void _onAmbient(double reading) {
    if (_snapOnNextReading) {
      // First reading since the app became visible: the room may have changed
      // while it was away, so jump straight to the right level.
      _snapOnNextReading = false;
      _ambient.reset();
      _ambient.add(reading);
      _snapToTarget();
      return;
    }
    final before = _ambient.value;
    if (_ambient.add(reading) != before) _rampToTarget();
  }

  /// Null when auto brightness has no reading yet; the system's brightness
  /// stays in charge until one arrives.
  double? _targetLevel() {
    if (_systemAuto) return _screenLevel;
    if (autoOn) {
      final a = _ambient.value;
      return a == null ? null : autoLevel(a);
    }
    return _settings.manualLevel;
  }

  void _snapToTarget() {
    final target = _targetLevel();
    if (target == null) return;
    _ramp?.cancel();
    _ramp = null;
    _level = target;
    _apply();
    notifyListeners();
  }

  /// Eases toward the target over about a second.
  void _rampToTarget() {
    if (!_running || _ramp != null) return;
    _ramp = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final target = _targetLevel();
      // No reading yet; the first one snaps or ramps on its own.
      if (target == null) {
        _ramp?.cancel();
        _ramp = null;
        return;
      }
      final d = target - _level;
      if (d.abs() < 0.003) {
        _level = target;
        _ramp?.cancel();
        _ramp = null;
      } else {
        _level += d * 0.12;
      }
      _apply();
      notifyListeners();
    });
  }

  void _apply() {
    if (!_running) return;
    // In system auto mode the backlight is handed back to the system, once.
    final backlight = _systemAuto ? null : split.backlight;
    final last = _appliedBacklight;
    final same = backlight == null || last == null ? backlight == last : (backlight - last).abs() < 0.0005;
    if (_applied && same) return;
    _applied = true;
    _appliedBacklight = backlight;
    _platform.setBrightness(backlight);
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
