# Naqsh build

Source for **نقش** (package `com.abaza.naqsh`), an on-device tool that turns a film poster into a folder icon.

## Build the APK

1. Open the **Actions** tab.
2. Pick **Build APK** and press **Run workflow**.
3. When the run finishes, the APK is on the run's page under **Artifacts**, and also attached to a new **Release** with a direct download link.

Pushing a tag that starts with `v` builds and publishes the same way.

## Signing

The release key is not in this repository. The workflow restores it from repository secrets: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.

Without those secrets the release build stops at signing, by design. A debug build needs no key: `flutter build apk --debug`.

## Local build

Needs Flutter 3.50.2 (Dart ^3.14.2), JDK 17 and the Android SDK with build-tools 35.

```
flutter pub get
flutter test
flutter build apk --release
```
