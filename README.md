# USYEI Monitor — Offline-first Android project

This project uses the existing Flutter app identity `com.upshift.useyi_monitor`.
The app is offline-first and stores members, attendance and settings locally with Hive.

## Build with GitHub + Codemagic
Upload the CONTENTS of this folder to the repository root. Run the `android-apk`
workflow in Codemagic. It runs `flutter pub get`, analysis, generates Android
launcher icons and builds the release APK.

## Important release/update note
To install as an update over an existing installation, the APK must be signed
with the SAME Android signing key as the installed app. This project preserves
the application ID, but cannot guarantee upgrade compatibility unless the
original Codemagic keystore/signing configuration is reused. Do not uninstall
the existing app as a test.

## Offline member profile
New registrations require full name, cohort, sex (M/F) and a profile photo.
Age and date of birth are optional. A member ID is generated in the form
`USYEI-YYYY-CNN-M/F-NNNN`. Organization is configured in the app's
Organization settings and copied into new profiles.

The QR contains the permanent member ID, not private profile information.
Scanning looks up the locally stored profile, including its photo. Another
device can only show that profile if its local database has been restored or
the record has been imported there.

Existing Hive student and attendance boxes and legacy fields are retained.
New fields have backward-compatible defaults.

## Launcher icon
`assets/icon/app_icon.png` is the standard icon and
`assets/icon/launcher_foreground.png` is the adaptive Android foreground.
Codemagic generates launcher resources before building.

Default staff PIN in the existing app remains `1234`; change it after setup.
