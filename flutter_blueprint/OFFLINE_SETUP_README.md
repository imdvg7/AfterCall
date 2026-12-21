# AfterCall — 100% Offline On-Phone Setup Guide (Zero Server / Zero Firebase)

This Git export is configured to run **completely locally inside your Android phone** using:
- **SQLite (`Drift`)** stored privately on your phone (settings, assets, compressed card images, blocklist, `contact_dispatch_log`, daily SMS cap).
- **Android Native Dual-SIM `SmsManager`** (`SIM 1` / `SIM 2` independently selectable).
- **Local WhatsApp / WhatsApp Business Intent + `FileProvider`** (`com.whatsapp` vs `com.whatsapp.w4b` independently selectable).
- **No Firebase project, no `google-services.json`, no cloud server, and no monthly API costs.**

## 1. Export to Git & Create Local Flutter Project
1. Click **GitHub** in AI Studio (or **Export Bundle** in the top bar) to pull the repository locally.
2. Copy the `flutter_blueprint/` contents into a fresh Flutter project root (if running standalone outside the web viewer):
   ```bash
   flutter create --org com.aftercall --project-name aftercall_mobile my_aftercall_app
   cp -r flutter_blueprint/* my_aftercall_app/
   cd my_aftercall_app
   ```

## 2. Add WorkManager Dependency in `android/app/build.gradle`
Inside `dependencies { ... }` of `android/app/build.gradle` (or `.kts`), ensure:
```gradle
implementation "androidx.work:work-runtime-ktx:2.9.1"
implementation "androidx.core:core-ktx:1.13.1"
```
Set `minSdk = 26` and `compileSdk = 35` (`targetSdk = 35`).

## 3. Generate Drift Code & Run Unit Tests
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test
```

## 4. Build & Install Offline APK on Your Phone
```bash
flutter build apk --release
```
Install `build/app/outputs/flutter-apk/app-release.apk` directly on your Android phone via USB or local file transfer.

## 5. Grant On-Phone Permissions Once
Open **AfterCall**, allow:
1. **Phone State & Call Log** (event-driven call end detection + dual-SIM discovery)
2. **Send SMS** (direct local SMS via your chosen SIM slot)
3. **Contacts** (optional, for *Skip Saved Contacts*)
4. **Notifications** (Android 13+, for one-tap WhatsApp / WhatsApp Business card dispatch)

Everything stays 100% inside your phone storage. No data ever leaves your device.
