# Build & Deploy Guide (Android APK, iOS IPA, Web/Laptop)

## Prerequisites

1. Install [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.27+ recommended).
2. Place your exact unmodified logo at `assets/images/dsk_logo.png`.
3. Generate platform wrapper files (first time only — keeps all existing `lib/`, `test/`, `AndroidManifest.xml`, `Info.plist`, and `web/index.html` intact; review any prompt before overwriting):
   ```bash
   flutter create . --platforms=android,ios,web --org com.dskagency
   ```
4. Verify your environment:
   ```bash
   flutter doctor
   flutter pub get
   ```

## Android APK Build (Windows / macOS / Linux)

1. Ensure Android Studio / Android SDK + JDK 17–21 are installed.
2. Check Gradle dependencies:
   - Minimum SDK: set `minSdk = 23` (required by recent Firebase Auth/Firestore plugins) in `android/app/build.gradle` or `build.gradle.kts`.
3. Build release APK (sideloadable directly onto Android phones):
   ```bash
   flutter build apk --release
   ```
   Output APK location:
   ```
   build/app/outputs/flutter-apk/app-release.apk
   ```
4. Transfer `app-release.apk` to the Android phone, enable **Install unknown apps** if prompted, and install.

## iOS Build & IPA (macOS with Xcode Required)

> iOS builds require a Mac with Xcode installed and an Apple Developer account (or free personal team for direct USB testing on your iPhone).

1. Run on macOS:
   ```bash
   cd ios && pod install && cd ..
   flutter build ipa --release
   ```
   Output IPA location:
   ```
   build/ios/ipa/
   ```
2. For direct installation on your iPhone without App Store distribution, open `ios/Runner.xcworkspace` in Xcode, select your Apple ID Signing Team, plug in the iPhone, and press **Run**.
3. Ensure `ios/Runner/GoogleService-Info.plist` is added after running `flutterfire configure`.

## Web / Laptop Build

Run locally on a laptop browser:
```bash
flutter run -d chrome
```

Build production web bundle:
```bash
flutter build web --release
```
Output folder: `build/web/`

Optional Firebase Hosting deploy (uses the included `firebase.json`):
```bash
firebase deploy --only hosting
```

## Troubleshooting

- **Logo not showing:** Confirm the file is named `dsk_logo.png` inside `assets/images/`, then run `flutter clean && flutter pub get`.
- **Android minSdk error:** Open `android/app/build.gradle.kts` (or `.gradle`) and ensure `minSdk = 23`.
- **iOS CocoaPods error:** Run `cd ios && pod repo update && pod install`.
