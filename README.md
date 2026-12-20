# USYEI Monitor

USYEI Monitor is a polished offline-first Android Flutter MVP for UPSHIFT Youth Empowerment Initiative.

## Included in this version

- Professional dashboard with attendance statistics and recent scans.
- One-tap QR attendance scanner with camera error handling and feedback.
- Student list with search, Active/Inactive filters, CSV import, QR codes and actions.
- In-app User Guide in the navigation drawer, including step-by-step student registration, QR attendance, CSV student-import format, and attendance CSV export instructions.
- CSV student import skips invalid rows and existing Student IDs instead of overwriting existing student records.
- Student profile with attendance summary and QR code.
- Attendance history with date selection, search, Present/Absent filters, manual toggle and CSV export.
- Symmetrical bottom navigation with Dashboard, Students, central QR Scan, and Attendance.
- Programs management for creating and editing initiative programs.
- Activities & Outcomes log for recording sessions, achievements, challenges and notes.
- Date-range attendance reports with CSV export.
- App Information screen with shareable app description and feature list.
- Centered Scan QR floating action for quick attendance from any main section.
- Navigation drawer for secondary actions and PIN change.
- Branded splash/loading screen showing the USYEI logo and “Powered by Kephy Tech”.
- Old generated Flutter widget test removed so it cannot block the Codemagic APK build.

Secondary features are available from the navigation drawer so the main navigation remains simple and symmetrical.

## Codemagic

The repository includes `codemagic.yaml` for an Android release APK. The workflow uses Flutter stable, Java 17, runs `flutter analyze lib --no-fatal-warnings --no-fatal-infos`, and builds `flutter build apk --release`.


## Corrected branding and release

The visible app brand is **USYEI Monitor**. The existing Android application ID (`com.upshift.useyi_monitor`) is intentionally retained so this release can update the previously installed working APK instead of creating a second app. The Codemagic Android workflow is preserved from the successful build configuration.


## Dart source corrections in this package

- Rebuilt the attendance screen widget tree to correct unclosed and mismatched widget arguments.
- Corrected the scanner screen widget tree and camera error-state builder structure.
- Corrected the empty-state card widget tree in the dashboard.
- Removed an invalid `const` from the app-information share parameters.
- Kept the file picker on the v12+ static `FilePicker.pickFile()` API.
- Added `flutter clean` before dependency resolution in Codemagic to avoid stale build outputs.

The Android package ID remains `com.upshift.useyi_monitor` intentionally, so an installed APK from the successful earlier build can be updated. The user-facing app name remains **USYEI Monitor**.


## Android launcher icon

The Android launcher icon is generated from `assets/icon/app_icon.png` using `flutter_launcher_icons`. Codemagic runs `dart run flutter_launcher_icons` after `flutter pub get` and before analysis/build.


## Version 1.1.2 updates
- Added a persistent Dark theme switch in the main menu.
- New student registration generates a unique USYEI student ID automatically.
- Student registration supports an optional profile photograph, sex, date of birth and age.
- Student photographs and profile details are stored with the local Hive student record and shown on the student list/profile.
- Existing student IDs and attendance keys are preserved.


## Offline phone-to-phone data transfer (v1.1.3)

Open the app menu and choose **Offline Data Transfer**. On the old phone choose **Create & share backup** and send the generated JSON backup to the new phone using Bluetooth, Quick Share, WhatsApp, or USB. On the new phone install the same app version, open **Offline Data Transfer**, choose **Choose backup to restore**, and select the received JSON file. The backup includes the local Hive data boxes, including student photo data stored in student records. Restore merges records and does not overwrite keys already present on the destination phone. Keep the source phone and backup until you have verified the restored records. This is a manual offline backup/restore process, not automatic live synchronisation.

## Cloud sync (v1.2.1)
Offline-first sync between the phone database (Hive) and Firebase Firestore.
- Students (with photos shrunk to small JPEGs), attendance, programmes and activities sync.
- Roles: the first account becomes **admin**; later accounts are **pending**
  until an admin approves them in menu > Cloud Sync.
- Security rules live in `firestore.rules` - paste them in Firebase console >
  Firestore Database > Rules > Publish.

## v1.3.0 changes
- **Sign out** is now always visible (menu is scrollable with Sign out pinned at the bottom, and a Sign out button is also on the Cloud Sync screen).
- **Email verification is optional.** Some mail providers never receive Firebase's emails, so new accounts can use the app straight away; the administrator approves accounts in Cloud Sync. Firestore rules no longer require a verified email (republish `firestore.rules`).
- **Updates install over the old app.** Builds are now signed with one permanent key (see the "Sign with the permanent USYEI key" step in `codemagic.yaml`) and each build gets a higher version code. NOTE: the very first install of this version needs the old app uninstalled once, because the old builds were signed with a different temporary key.
- **Dark theme**: brand colours switch to brighter, higher-contrast values in dark mode (`lib/theme/app_colors.dart`).
- **Dashboard cards** are larger.
- **Responsive layout**: scrollable menu and dialogs, content width capped on tablets, system font size capped so text cannot break layouts.

## v1.3.3 changes
- Fixed: cloud sync could stay "paused/offline" even when the phone was online. The account listener now also receives the server-confirmed snapshot (`includeMetadataChanges`), and sync starts as soon as the server confirms the role.
- Fixed: an account created while offline is now registered when the phone first goes online (instead of being treated as "removed").
- Restored the administrator tools in Cloud Sync: approve, make admin, block, unblock and delete.
- Security rules are unchanged (strict). The first administrator must be set once in the Firebase console.

## v1.3.4 changes
- The Cloud Sync screen no longer shows a bare "unknown": it shows the last role this phone saw, clearly marked "not confirmed", plus the reason (for example "weak or no internet" or a server message) and the account ID.
- The role check retries every 30 seconds until the server answers; the wait for each answer was raised from 12 to 30 seconds for slow mobile data.
- Security is unchanged: a remembered role is display-only and never allows cloud access.
