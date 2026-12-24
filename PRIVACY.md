# Big Black Clock privacy policy

Effective 22 December 2026.

Big Black Clock is made by Anthony Baney, for Android and iPhone. It does not collect, share or sell any personal data.

- **No internet access.** The app contains no networking code. On Android it does not request the internet permission, so it cannot send anything off your phone. The privacy policy link opens in your browser, which fetches the page, and the version link opens the app's page in Google Play or the App Store.
- **No accounts, ads, analytics or crash reporting**, and no third-party code that does any of these.
- **Settings stay on your phone.** Your clock color, brightness and display choices are saved in the app's own storage. Uninstalling the app deletes them. If you back up your phone (Android's device backup or iCloud Backup), the backup may include them; Google or Apple stores that backup under your account, and the developer has no access to it.

## What the app reads, and why

Everything below stays on your phone and is used only to draw the clock. None of it is saved or sent anywhere.

- **The light sensor** (Android), to set the screen brightness.
- **The screen's brightness** (iPhone), to show the level iOS Auto-Brightness has chosen. iOS does not let apps read the light sensor.
- **The motion sensor** (iPhone), to turn the clock the way the phone is held, even with rotation lock on.
- **The battery level and whether a charger is connected**, to draw the battery.
- **Your next alarm** (Android only; iOS does not let apps read alarms), to show it under the time. By default the app uses the next-alarm information Android gives every app. If you choose to grant two optional permissions over USB (`DUMP` and `PACKAGE_USAGE_STATS`, described in the [README](README.md)), it reads the system's list of scheduled alarms instead. That list also names the apps that set each alarm; the app uses only the alarm times and whether each alarm opens an alarm screen. Android requires `PACKAGE_USAGE_STATS` for reading that list; the app does not read your app usage history.
- **Your notifications' icons** (Android only, and only if you turn on "Show notifications" and give the app notification access in Android's settings), to show them under the time the way the status bar does. Android's notification access would let an app read whole notifications; this app reads only which app each one is from and its small icon, never its title, text or contents. It listens only while the clock is on screen with the setting on. You can take the access back at any time in Android's settings.

## Changes

If this policy changes, the new version will be posted here with a new effective date.

## Contact

Questions about this policy or your privacy: email [bigblackclock@iambaney.zip](mailto:bigblackclock@iambaney.zip), or open an issue at <https://github.com/iambaney/big-black-clock/issues>.
