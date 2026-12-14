# TaskMate

TaskMate is a Flutter student task and deadline manager. It uses a local SQLite database for accounts and tasks, locally persisted sessions, a table calendar, and local deadline notifications. Accounts and data stay on the device; there is no cloud authentication, synchronization, or email password recovery.

## Prerequisites

- Flutter stable SDK
- An Android device/emulator or iOS simulator
- Xcode on macOS for iOS builds

## Local data and authentication

TaskMate creates its SQLite database on first launch. Registration stores a username, email, and PBKDF2-SHA256 password hash; the password itself is never stored. Sign-in is required on every launch, while local accounts and tasks remain stored on the device. Each task is linked to its owning local account. Uninstalling the app or clearing its storage removes this data.

## App icon and splash

The validated 1254×1254 source image is stored at `assets/branding/taskmate_icon.png`. Launcher icons and the native splash were generated with:

```powershell
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Android adaptive and standard launcher assets plus iOS AppIcon assets are generated from that source. The native splash uses the deep-indigo background without the large illustration, with a minimalist vector logo on Android 12 and later. Flutter displays a simple TaskMate mark with a pulsing loading animation while local services initialize.

## Profile

The profile screen supports editing the local username and email and choosing or taking a profile picture. Pictures are copied into the app's private documents directory and remain on the device. iOS requests camera and photo-library access with purpose-specific prompts; Android opens the system camera or photo picker.

## Android notifications

The app declares the Android POST_NOTIFICATIONS permission and an `taskmate_deadlines` notification channel. Android 13+ prompts the user through the app permission API. Android 12 or earlier normally allows notifications by default.

## iOS notifications

Open the Runner project in Xcode on macOS, enable Push Notifications capability if required for package integration, and ensure Notification Background Modes if you need background delivery. The app requests alert, badge, and sound permission at runtime and on the Notification settings control.

## Run

```powershell
flutter pub get
flutter run
```

For Android: `flutter run -d android`. For a specific Android APK: `flutter build apk`.

For iOS on macOS:

```bash
cd ios
pod install
cd ..
flutter run -d ios
flutter build ios
```

## Test flow

1. Register a new account.
2. Verify login is required again after app restart and account data remains saved.
3. Create tasks with future due times and reminders.
4. Complete, reopen, edit, and delete a task.
5. Test search, completion filters, and category/priority filters.
6. Confirm calendar dates and selected-day lists use saved local tasks.
7. Sign out and verify another local account cannot see another user's tasks.

No sample tasks are included in production code. TaskMate does not require Firebase platform configuration or an internet connection for account and task features.
