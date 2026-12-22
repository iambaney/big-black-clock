// Renders the store screenshots from the app's own widgets, with a fixed
// time, alarm and battery: Google Play's 1080x1920 and 1920x1080 PNGs to
// build/screenshots/android, and the App Store's 6.9-inch iPhone 1320x2868
// and 2868x1320 to build/screenshots/ios. tool/graphics.py then copies them
// into the store listings.
//
// Usage, from the repo root, on a Mac (the iPhone screenshots use its system
// font): flutter test tool/screenshots_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bigblackclock/app.dart';
import 'package:bigblackclock/clock_controller.dart';
import 'package:bigblackclock/platform/clock_platform.dart';
import 'package:bigblackclock/settings/settings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = 'build/screenshots';

/// Roboto, Android's default font, ships with the Flutter SDK; the test runs
/// in `bin/cache/artifacts/engine/<platform>/flutter_tester`.
final _fonts = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';

/// San Francisco, iOS's system font, as macOS ships it.
const _sanFrancisco = '/System/Library/Fonts/SFNS.ttf';

/// One store's phone: its screen, its font, and what the app can do there.
class _Phone {
  const _Phone(
    this.name, {
    required this.portrait,
    required this.dpr,
    required this.font,
    required this.platform,
    required this.capabilities,
    this.portraitPadding = FakeViewPadding.zero,
    this.landscapePadding = FakeViewPadding.zero,
  });

  final String name;
  final Size portrait;
  final double dpr;
  final String font;
  final TargetPlatform platform;
  final Capabilities capabilities;

  /// The safe area's insets in physical pixels.
  final FakeViewPadding portraitPadding;
  final FakeViewPadding landscapePadding;
}

/// 1080x1920 pixels is then a 450x800dp screen, tall enough (like the S21's
/// 800dp) that the open panel leaves the date line visible.
const _android = _Phone(
  'android',
  portrait: Size(1080, 1920),
  dpr: 2.4,
  font: 'Roboto',
  platform: TargetPlatform.android,
  capabilities: Capabilities(ambientLight: true, nextAlarm: true, battery: true),
);

/// The 6.9-inch iPhone that App Store Connect asks for, with an iPhone 18 Pro
/// Max's insets for the Dynamic Island and home indicator, as the Simulator
/// reports them in immersive mode. iOS lets apps read neither the light
/// sensor nor alarms.
const _iphone = _Phone(
  'ios',
  portrait: Size(1320, 2868),
  dpr: 3,
  font: 'San Francisco',
  platform: TargetPlatform.iOS,
  capabilities: Capabilities(systemBrightness: true, battery: true),
  portraitPadding: FakeViewPadding(top: 186, bottom: 102),
  landscapePadding: FakeViewPadding(left: 186, right: 186, bottom: 60),
);

class _FakePlatform implements ClockPlatform {
  _FakePlatform(this._capabilities, this._alarm, this._battery);

  final Capabilities _capabilities;
  final DateTime? _alarm;
  final Battery _battery;

  @override
  Future<Capabilities> capabilities() async => _capabilities;

  /// A dim evening room.
  @override
  Stream<double> ambient() => Stream.value(0.42);

  @override
  Stream<DateTime?> nextAlarm() => Stream.value(_alarm);

  @override
  Stream<Battery> battery() => Stream.value(_battery);

  /// About where iOS's Auto-Brightness puts the same room.
  @override
  Stream<double> screenBrightness() => Stream.value(0.7);

  @override
  Stream<Tilt> tilt() => const Stream.empty();

  @override
  Future<bool> notificationAccess() async => false;

  @override
  Future<void> openNotificationAccess() async {}

  @override
  Stream<List<Uint8List>> notifications() => const Stream.empty();

  @override
  Future<void> setBrightness(double? level) async {}

  /// No version line, so the screenshots do not go out of date.
  @override
  Future<String?> appVersion() async => null;

  @override
  Future<void> openUrl(String url) async {}

  @override
  Future<String?> loadSettings() async => null;

  @override
  Future<void> saveSettings(String encoded) async {}
}

/// The test environment draws text that names no font family in a font of
/// blocks, whatever fonts are loaded. Each phone draws it in its system font,
/// so name that on every laid-out paragraph.
void _useFont(RenderObject node, String family) {
  if (node is RenderParagraph) {
    final span = node.text as TextSpan;
    node.text = TextSpan(
      text: span.text,
      children: span.children,
      style: (span.style ?? const TextStyle()).copyWith(fontFamily: family),
    );
  }
  node.visitChildren((child) => _useFont(child, family));
}

HSVColor _hsv(double h, double s, double v) => HSVColor.fromAHSV(1, h, s, v);

void main() {
  setUpAll(() async {
    ByteData font(String path) => ByteData.sublistView(File(path).readAsBytesSync());
    final roboto = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      roboto.addFont(Future.value(font('$_fonts/Roboto-$weight.ttf')));
    }
    await roboto.load();
    await (FontLoader('San Francisco')..addFont(Future.value(font(_sanFrancisco)))).load();
  });

  Future<void> shoot(
    WidgetTester tester,
    _Phone phone,
    String name, {
    required bool landscape,
    required DateTime now,
    required Settings settings,
    DateTime? alarm,
    Battery battery = (percent: 80, charging: true),
    Future<void> Function()? interact,
  }) async {
    tester.view.physicalSize = landscape ? phone.portrait.flipped : phone.portrait;
    tester.view.devicePixelRatio = phone.dpr;
    tester.view.padding = tester.view.viewPadding = landscape ? phone.landscapePadding : phone.portraitPadding;
    addTearDown(tester.view.reset);
    final controller = ClockController(
      platform: _FakePlatform(phone.capabilities, alarm, battery),
      settings: settings,
      clock: () => now,
    );
    final key = GlobalKey();
    // Until _useFont, text is laid out in the test's font of blocks, wider
    // than any phone's, which can overflow a row of the panel (laid out even
    // while hidden). Overflow in the phone's own font is still reported.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
    };
    await tester.pumpWidget(RepaintBoundary(key: key, child: ClockApp(controller: controller)));
    await tester.pump(const Duration(milliseconds: 50));
    if (interact != null) await interact();
    await tester.pump(const Duration(milliseconds: 500));
    FlutterError.onError = onError;
    _useFont(key.currentContext!.findRenderObject()!, phone.font);
    await tester.pump();
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: phone.dpr);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_out/${phone.name}/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
    controller.stop();
    await tester.pumpWidget(const SizedBox());
  }

  Future<void> openPanel(WidgetTester tester) async {
    await tester.tapAt(const Offset(200, 20));
    // The first frame starts the slide; the second runs it to the end.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  // Monday night; the alarm is Tuesday morning. iOS shows no alarm. Every
  // shot is in 24-hour time: the face paints AM/PM itself, out of reach of
  // _useFont.
  final monday = DateTime(2026, 11, 16, 22, 47);
  final tuesday = DateTime(2026, 11, 17, 6, 30);

  for (final phone in [_android, _iphone]) {
    // Draws the panel as the phone's platform does (no "Close app" on iOS).
    final variant = TargetPlatformVariant.only(phone.platform);

    group(phone.name, () {
      testWidgets('1 landscape, red', (tester) async {
        await shoot(tester, phone, '1', landscape: true, now: monday, alarm: tuesday,
            settings: const Settings(use24h: true));
      }, variant: variant);

      testWidgets('2 portrait, amber, alarm days away', (tester) async {
        await shoot(tester, phone, '2', landscape: false, now: DateTime(2026, 11, 20, 23, 18),
            alarm: DateTime(2026, 11, 23, 7, 0), battery: (percent: 64, charging: true),
            settings: Settings(use24h: true, clockColor: _hsv(38, 1, 1)));
      }, variant: variant);

      testWidgets('3 landscape, green with seconds', (tester) async {
        await shoot(tester, phone, '3', landscape: true, now: DateTime(2026, 11, 17, 14, 5, 36),
            alarm: tuesday.add(const Duration(days: 1)), battery: (percent: 47, charging: false),
            settings: Settings(use24h: true, showSeconds: true, clockColor: _hsv(130, 0.9, 1)));
      }, variant: variant);

      testWidgets('4 settings', (tester) async {
        await shoot(tester, phone, '4', landscape: false, now: monday, alarm: tuesday,
            settings: const Settings(use24h: true), interact: () => openPanel(tester));
      }, variant: variant);

      testWidgets('5 colors', (tester) async {
        await shoot(tester, phone, '5', landscape: false, now: monday, alarm: tuesday,
            settings: Settings(use24h: true, clockColor: _hsv(190, 0.85, 1), backgroundColor: _hsv(225, 0.7, 0.16)),
            interact: () async {
          await openPanel(tester);
          await tester.tap(find.text('Clock color'));
          await tester.pump(const Duration(milliseconds: 300));
        });
      }, variant: variant);
    });
  }
}
