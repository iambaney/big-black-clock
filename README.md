<img width="1920" height="1080" alt="Huge red seven-segment digits reading 22:47 on black, with the date, next alarm and a charging battery below." src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" />

# Big Black Clock

A huge, quiet desk and nightstand clock for Android and iPhone. Seven-segment digits in any color on black, brightness that follows the room, and the date, next alarm and battery under (or over) the time, with the notification icons too on Android. One small settings panel; no ads, no accounts and no internet access.

Built with Flutter and no packages beyond the SDK. Everything platform-specific (light sensor, brightness, next alarm, battery, notification icons, tilt, settings storage, opening links) is behind a platform channel: two Kotlin files (the bridge and the notification listener) and one Swift file. iOS gives apps neither a light reading, the alarms nor other apps' notifications, so on iPhone brightness follows iOS's own Auto-Brightness (Settings > Accessibility > Display & Text Size; with it off, auto brightness stays put), and the next alarm and notification icons are not shown. As on Android, the iPhone clock follows the phone's tilt even with rotation lock on.

## Layout

- `lib/clock/`: the face (seven-segment painter, layout, time and alarm labels).
- `lib/brightness/`: the auto-brightness curve and the backlight/scrim split.
- `lib/settings/`: the settings, their encoding, and the settings panel.
- `lib/platform/`: the Dart side of the platform channel.
- `lib/clock_controller.dart`: the app's state; `lib/app.dart`: the one screen.
- `android/app/src/main/kotlin/zip/iambaney/bigblackclock/ClockBridge.kt`: the Android side; `NotificationListener.kt` beside it reads the notification icons.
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

With `android/key.properties` in place (see [Release on Google Play](#release-on-google-play)), release builds are signed with the upload key and debug builds with Android's debug key. Android will not install one over the other, so switching between them takes `adb uninstall zip.iambaney.bigblackclock` first, which erases the settings and the grants below. Avoid `--split-per-abi` too: it adds 2000 to the version code, which blocks installing a debug build over it even with the same key.

## Accurate next alarm (optional, one time)

Android only tells apps about the earliest "alarm clock" on the phone, and some apps register background timers that way (on Samsung phones, Find My Mobile does it all day). Without help, the clock shows the next alarm only when the earliest entry is a real one, and nothing otherwise. To let it read the full alarm list instead, grant two permissions over USB once after installing, then close and reopen the app:

```sh
adb shell pm grant zip.iambaney.bigblackclock android.permission.DUMP
adb shell pm grant zip.iambaney.bigblackclock android.permission.PACKAGE_USAGE_STATS
```

Updates keep the grants; uninstalling removes them. Neither permission gives network access; the app has none.

## Notification icons (Android)

"Show notifications" mirrors the status bar's notification icons in the line with the date: one per app, newest first, at most five, and only notifications that alerted (silent and minimized ones stay off the status bar too), leaving out media players, which show in quick settings instead. Turning it on opens Android's notification access page; the icons appear once access is given. The listener is bound only while the clock is on screen with the setting on, and reads only each notification's app and small icon. Loading another app's icon needs that app to be visible to this one, which the manifest's `<queries>` entry gives for every app with a launcher icon; notifications from apps without one (some system services) are skipped.

## Develop for iPhone

Needs Xcode 26 or later, selected with `xcode-select`.

- **Simulator:** `open -a Simulator && flutter run -d "iPhone 18 Pro"` (any name `flutter devices` lists). The Simulator's brightness is fixed and it has no accelerometer or battery, so those features do nothing there; Cmd-arrow rotates it.
- **iPhone or iPad:** turn on Developer Mode (Settings > Privacy & Security), connect it by USB, trust the Mac, then `flutter run -d <device-id>`. The app is iPhone-only and runs on an iPad in iPhone compatibility mode. Debug builds start only from `flutter run`; for everyday use, install a release build with `flutter run --release`.

Swift, storyboard or `Info.plist` changes need a fresh `flutter run`.

## Release on Google Play

1. Raise the version in `pubspec.yaml`, which reads `name+build` (`1.3.0+6`). Every upload needs a higher build number, so raise both together.
2. Run `flutter build appbundle` and upload `build/app/outputs/bundle/release/app-release.aab`.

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
2. Run `flutter build ipa --release`. Xcode signs it with the team set in the Xcode project.
3. Upload `build/ios/ipa/*.ipa` with Apple's Transporter app, or from Xcode's Organizer. It appears in TestFlight after processing; `Info.plist` already answers the export-compliance question (no non-exempt encryption).

The listing text and screenshots are in `fastlane/metadata/ios/en-US/`.

## Build in GitHub Actions

Either store's upload can also be built by the Build workflow (Actions > Build > Run workflow), from the branch it runs on. The run keeps the bundle or IPA, named after the version; uploading to the store stays manual. Its signing comes from repository secrets:

- Android: `UPLOAD_KEYSTORE` (the upload keystore, base64) and `UPLOAD_PASSWORD`.
- iOS: `IOS_DISTRIBUTION_P12` (an Apple Distribution certificate with its key, exported from Xcode as a `.p12`, base64), `IOS_DISTRIBUTION_PASSWORD` (the `.p12`'s password) and `IOS_PROFILE` (an App Store provisioning profile named "Big Black Clock App Store", base64). `ios/ExportOptions.plist` refers to the profile by that name. The certificate and profile expire after a year: make new ones, give the profile the same name, and replace the three secrets. Local builds keep Xcode's automatic signing.

## Icons, store graphics and screenshots

Every image is drawn from the face's own seven-segment geometry: the launcher icon, the iOS app icons, the Play icon and feature graphics, the App Store header and search images, and both stores' screenshots. To regenerate them (needs Python 3 with Pillow, and a Mac for the iPhone screenshots' system font):

```sh
flutter test tool/screenshots_test.dart   # only to redo the screenshots
python3 tool/graphics.py
```

The screenshots are rendered from the app's real widgets, with a fixed time, alarm and battery, at the size each store asks for.

## Test

```sh
flutter test
```
