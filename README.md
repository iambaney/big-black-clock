<img width="1920" height="1080" alt="Huge red seven-segment digits reading 22:47 on black, with the date, next alarm and a charging battery below." src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" />

# Big Black Clock

A huge, quiet desk and nightstand clock for Android and iPhone. Seven-segment digits in your own colors, brightness that follows the room, and the date, next alarm and battery under the time. One small settings panel; no ads, no accounts and no internet access.

Built with Flutter and no packages beyond the SDK. Everything platform-specific (light sensor, brightness, next alarm, battery, tilt, settings storage, opening the privacy policy) is one Kotlin file and one Swift file behind a platform channel. iOS gives apps neither a light reading nor the alarms, so on iPhone brightness follows iOS's own Auto-Brightness (Settings > Accessibility > Display & Text Size; with it off, auto brightness stays put) and the next alarm is not shown. In exchange, the iPhone clock follows the phone's tilt even with rotation lock on, as Android's does.

## Layout

- `lib/clock/`: the face (seven-segment painter, layout, time and alarm labels).
- `lib/brightness/`: the auto-brightness curve and the backlight/scrim split.
- `lib/settings/`: the settings, their encoding, and the settings panel.
- `lib/platform/`: the Dart side of the platform channel.
- `lib/clock_controller.dart`: the app's state; `lib/app.dart`: the one screen.
- `android/app/src/main/kotlin/zip/iambaney/bigblackclock/ClockBridge.kt`: the Android side.
- `ios/Runner/ClockBridge.swift`: the iOS side.
- `test/`: unit tests. `tool/`: the icon, store graphic and screenshot generators.
- `fastlane/metadata/android/en-US/`: the Google Play listing. `fastlane/metadata/ios/en-US/`: the App Store listing. `PRIVACY.md`: the privacy policy.

## Develop on an Android phone

1. Enable Developer options on the phone, then connect it by USB, or pair it over Wi-Fi: turn on Wireless debugging, choose "Pair device with pairing code", and run `adb pair <ip>:<port> <code>`.
2. Check that `flutter devices` lists the phone.
3. Run `flutter run -d <device-id>`. Press `r` to hot-reload after editing Dart code, or `R` to hot-restart. Kotlin or manifest changes need a fresh `flutter run`.

## Install on Android for everyday use

Debug builds are slower. For the nightstand, install a release build:

```sh
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

With `android/key.properties` in place (see [Release on Google Play](#release-on-google-play)), release builds are signed with the upload key and debug builds with Android's debug key. Android will not install one over the other, so switching between them takes `adb uninstall zip.iambaney.bigblackclock` first, which erases the settings and the grants below. Avoid `--split-per-abi` too: it raises the version code to 2001, which blocks installing a debug build over it even with the same key.

## Accurate next alarm (optional, one time)

Android only tells apps about the earliest "alarm clock" on the phone, and some apps register background timers that way (on Samsung phones, Find My Mobile does it all day). Without help, the clock shows the next alarm only when the earliest entry is a real one, and nothing otherwise. To let it read the full alarm list instead, grant two permissions over USB once after installing, then close and reopen the app:

```sh
adb shell pm grant zip.iambaney.bigblackclock android.permission.DUMP
adb shell pm grant zip.iambaney.bigblackclock android.permission.PACKAGE_USAGE_STATS
```

Updates keep the grants; uninstalling removes them. Neither permission gives network access; the app has none.

## Develop for iPhone

Needs Xcode 26 or later, selected with `xcode-select`.

- **Simulator:** `open -a Simulator && flutter run -d "iPhone 18 Pro"` (any name `flutter devices` lists). The Simulator's brightness is fixed and it has no accelerometer or battery, so those features do nothing there; Cmd-arrow rotates it.
- **iPhone or iPad:** turn on Developer Mode (Settings > Privacy & Security), connect it by USB, trust the Mac, then `flutter run -d <device-id>`. The app is iPhone-only and runs on an iPad in iPhone compatibility mode. Debug builds start only from `flutter run`; for everyday use, install a release build with `flutter run --release`.

Swift, storyboard or `Info.plist` changes need a fresh `flutter run`.

## Release on Google Play

1. Raise the version in `pubspec.yaml`. It reads `name+build`, for example `1.0.0+1`. Google Play needs a higher build number for every upload, so raise both together: `1.0.1+2`, then `1.1.0+3`, and so on. Put the release notes in `fastlane/metadata/android/en-US/changelogs/<build>.txt`.
2. Run `flutter build appbundle --split-debug-info=build/symbols` and upload `build/app/outputs/bundle/release/app-release.aab`. Splitting out the debug symbols makes the app about 0.3 MB smaller; Dart stack traces then need `flutter symbolize` with that build's symbols.

Release builds are signed with the upload key named in `android/key.properties`, which git ignores:

```properties
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/absolute/path/to/upload-keystore.jks
```

Keep the keystore and its password backed up somewhere other than this machine. Without `key.properties`, release builds fall back to the debug key, which Play rejects.

## Release on the App Store

1. Raise the version in `pubspec.yaml` as for Google Play; both stores share it.
2. Run `flutter build ipa --release --split-debug-info=build/symbols`. Xcode signs it with the team set in the Xcode project.
3. Upload `build/ios/ipa/*.ipa` with Apple's Transporter app, or from Xcode's Organizer. It appears in TestFlight after processing; `Info.plist` already answers the export-compliance question (no non-exempt encryption).

The listing text and screenshots are in `fastlane/metadata/ios/en-US/`.

## Build in GitHub Actions

Either store's upload can also be built by the Build workflow (Actions > Build > Run workflow), from the branch it runs on. The run keeps the bundle or IPA, named after the version, and its debug symbols; uploading to the store stays manual. Its signing comes from repository secrets:

- Android: `UPLOAD_KEYSTORE` (the upload keystore, base64) and `UPLOAD_PASSWORD`.
- iOS: `IOS_DISTRIBUTION_P12` (an Apple Distribution certificate with its key, exported from Xcode as a `.p12`, base64), `IOS_DISTRIBUTION_PASSWORD` (the `.p12`'s password) and `IOS_PROFILE` (an App Store provisioning profile named "Big Black Clock App Store", base64). `ios/ExportOptions.plist` refers to the profile by that name. The certificate and profile expire after a year: make new ones, give the profile the same name, and replace the three secrets. Local builds keep Xcode's automatic signing.

## Icons, store graphics and screenshots

Every image is drawn from the face's own seven-segment geometry: the launcher icon, the iOS app icons, the Play icon and feature graphics, the App Store header and search images, and both stores' screenshots. To regenerate them (needs Python 3 with Pillow, and a Mac for the iPhone screenshots' system font):

```sh
flutter test tool/screenshots_test.dart   # only to redo the screenshots
python3 tool/graphics.py
```

The screenshots are rendered from the app's real widgets with a fixed time, alarm and battery, as each platform draws them: the iPhone ones at the App Store's 6.9-inch size, with no alarm and the iPhone's safe areas. They use 24-hour time, because the test environment cannot draw the face's AM/PM in the phone's own font.

## Test

```sh
flutter test
```
