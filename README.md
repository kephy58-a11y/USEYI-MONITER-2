# USYEI Monitor — Offline Edition 1.2.0

This project is an offline-first Flutter Android app. It stores its working records locally on the device using Hive. Firebase is not included in this release.

## Included baseline features
- Dashboard and attendance statistics
- QR attendance scanner and QR code display
- Student list, search, active/inactive filters and CSV import
- Student profiles and attendance summaries
- Attendance history, manual corrections and CSV export
- Programs, activities, outcomes and reports
- Staff PIN screen and app information/share
- Persistent light/dark appearance switch in the navigation drawer

## Upgrade compatibility
- The Flutter project name remains `useyi_monitor`.
- The Android application ID is intended to remain `com.upshift.useyi_monitor`.
- Version is increased to `1.2.0+3` so Android accepts it as a newer release.
- **Android also requires the new APK to be signed with the same signing certificate as the installed APK.** Use the same Codemagic signing keystore used for the currently installed app. If the old key is unavailable or a different key is used, Android will reject the update; uninstalling first may be required but can erase local app data. Back up/export app data before any reinstall.

## Codemagic
The workflow creates the Android platform if it is absent, installs dependencies, generates the launcher icon, analyzes Dart code and builds a release APK. Configure/reuse the existing Android release keystore in Codemagic before building an update APK. Do not create a new signing key for this update.

## Build
```bash
flutter pub get
flutter analyze lib
flutter build apk --release
```

This source ZIP has not been compiled in this environment. Run the Codemagic build and test the APK on the phone before treating it as a verified release.
