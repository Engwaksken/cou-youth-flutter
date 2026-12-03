# Store Release Guide

App identity (both platforms): **`org.churchofuganda.youth`** · display name **COU Youth App**.
Version comes from `pubspec.yaml` → `version: <name>+<build>`. Bump the build number (`+N`) for every upload to either store.

---

## Blockers to resolve before first submission

Remaining steps outside the codebase:

- [x] **Deploy the backend first.** Done: both pages below are live. Account deletion and the privacy policy live in `cou-youth-platform-base`; the mobile build calls `DELETE /api/v1/me` and links to the web pages below.
  - Privacy policy URL (both store listings): `https://couyp.kemmytech.com/privacy`, reviewed by the ministry before publishing
  - Account deletion URL (Play Console → Data safety): `https://couyp.kemmytech.com/account/delete`
  - In the app: Profile → **Delete account** (password confirmation) and **Privacy Policy**; the sign-up screen also links the policy.
- [ ] **Firebase on iOS.** `ios/Runner/GoogleService-Info.plist` is missing. Register an iOS app with bundle ID `org.churchofuganda.youth` in the Firebase project, download the plist into `ios/Runner/` (git-ignored), and upload an APNs Auth Key (.p8) under Firebase → Project settings → Cloud Messaging. Without these, push notifications silently fail on iOS.
- [ ] **Firebase on Android.** Confirm the Android app in Firebase uses `org.churchofuganda.youth` and add the **SHA-1/SHA-256 of the upload key and the Play App Signing key** (Play Console → App integrity).
- [ ] **Demo account for reviewers.** Both stores need working login credentials in the review notes.

---

## Before every build: sync the logo and app icon

The app icon and start-screen logo come from the system logo and favicon uploaded in
Admin > Settings > Appearance on the platform. Launcher icons are compiled into the
app, so refresh them before each store build:

```
dart run tool/sync_brand_assets.dart
```

It reads `/branding`, downloads the app icon (the favicon when it is at least 192 px,
otherwise the logo) and the logo, writes `assets/branding/`, and regenerates the
Android and iOS launcher icons. Use `--api <url>` for another server. Upload PNGs of
at least 1024×1024 for sharp icons; SVG uploads cannot be converted. Commit the
changed images. The app's name, short name and tagline come from the platform at
run time and need no rebuild.

---

## Android — Google Play

### 1. Create the upload keystore (once, keep it safe and backed up)

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\upload-keystore.jks -storetype JKS `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

### 2. Create `android/key.properties` (git-ignored, never commit)

```properties
storePassword=<password>
keyPassword=<password>
keyAlias=upload
storeFile=C:/Users/<you>/upload-keystore.jks
```

Without this file, release builds fall back to the debug key, and Play Console rejects those.

### 3. Build

```powershell
flutter clean; flutter pub get
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Output: `build/app/outputs/bundle/release/app-release.aab`. Keep `build/symbols` for each release so crash stack traces can be de-obfuscated.

### 4. Play Console

- Create the app and opt into **Play App Signing**.
- Upload the `.aab` to **Internal testing** first, then promote to Production.
- Complete: Store listing (short + full description, 512×512 icon, 1024×500 feature graphic, at least 2 phone screenshots), **Data safety** form (account info, profile photo, device/push token, biometric use stays on device), Content rating, Target audience (if under-18 users are allowed, Families policy applies), Privacy policy URL, **Account deletion URL**.
- New personal developer accounts must run a closed test with 12+ testers for 14 days before production access.

---

## iOS without a Mac: Codemagic cloud build

`codemagic.yaml` builds the iOS app on a Codemagic Mac, signs it and uploads it to
TestFlight. The free plan's 500 Mac minutes a month cover many builds (about 15–25
minutes each).

### One-time set-up

1. **Apple Developer Program** (US$99/year) at developer.apple.com, as the ministry
   (organisation enrolment needs a D-U-N-S number) or as a person.
2. **Register the app** in App Store Connect (appstoreconnect.apple.com) → Apps → **+** → New App:
   - Platform iOS, name **COU Youth App**, bundle ID **`org.churchofuganda.youth`**.
   - If the bundle ID is not in the list, add it first under Certificates, Identifiers & Profiles →
     Identifiers, with the **Push Notifications** capability.
3. **API key for Codemagic.** App Store Connect → Users and Access → Integrations →
   App Store Connect API → generate a key with the **App Manager** role. Note the Issuer
   ID and Key ID, and download the `.p8` file (it can be downloaded only once).
4. **Codemagic.** Sign up at codemagic.io with GitHub and add the `cou-youth-flutter` repository.
   - Team settings → Team integrations → **Developer Portal** → add the key from step 3 and
     name it exactly **`codemagic`** (the name `codemagic.yaml` uses).
5. **Firebase for iOS (push notifications).** In the Firebase project, add an iOS app with
   bundle ID `org.churchofuganda.youth`, download `GoogleService-Info.plist`, and upload an
   APNs Auth Key (.p8, from Apple: Certificates, Identifiers & Profiles → Keys) under
   Project settings → Cloud Messaging. Then in Codemagic → the app → Environment variables,
   add a variable **`GOOGLE_SERVICE_INFO_PLIST`** in a group named **`firebase`**, marked
   secure, whose value is the base64 of the plist:
   - Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("GoogleService-Info.plist"))`
   - Without it the app still builds and runs; only iOS push notifications are off.

### Each release

1. Bump `version:` in `pubspec.yaml` when the version name changes (e.g. `1.0.1+2`).
   The iOS build number is set automatically from Codemagic's build counter.
2. Codemagic → the app → **Start new build** → workflow **iOS → TestFlight**, branch `main`.
3. When it finishes, the build appears in App Store Connect → TestFlight after Apple's
   processing (often 10–30 minutes). Install it with the TestFlight app on an iPhone.
4. App Store Connect → the app → the version → choose that build, fill in the listing
   (see section 4 below), and **Submit for Review**.

---

## iOS — App Store (with a Mac and Xcode)

### 1. Apple Developer setup

- Register App ID `org.churchofuganda.youth` with the **Push Notifications** capability.
- Create the app in App Store Connect with the same bundle ID.

### 2. Xcode project

```bash
flutter pub get
open ios/Runner.xcworkspace
```

In **Runner → Signing & Capabilities**: select your Team, enable "Automatically manage signing", and confirm **Push Notifications** and **Background Modes → Remote notifications** are shown. Both are already wired through `Runner.entitlements` and `Info.plist`. Xcode switches `aps-environment` to production automatically when archiving for the App Store.

### 3. Build and upload

```bash
flutter build ipa --release --obfuscate --split-debug-info=build/symbols
```

Upload `build/ios/ipa/*.ipa` with **Transporter** or Xcode → Organizer → Distribute App. Test via TestFlight, then submit.

### 4. App Store Connect

- Screenshots: 6.9" iPhone (required). iPad screenshots are also required because the app currently supports iPad; if you don't want to ship for iPad, set `TARGETED_DEVICE_FAMILY = 1` in Xcode.
- App Privacy questionnaire (matches the Play Data safety answers), age rating, privacy policy URL, support URL, and the review demo account.
- Export compliance: already declared in `Info.plist` (`ITSAppUsesNonExemptEncryption = false`, HTTPS only).

---

## Already configured in the repo

| Area | Setting |
|---|---|
| Android signing | `key.properties`-driven release signing config |
| Android shrinking | R8 minify + resource shrinking on release |
| Android permissions | `INTERNET`, `POST_NOTIFICATIONS` (Android 13+), `USE_BIOMETRIC` |
| Android target | `targetSdk 37` (meets Play's target API requirement) |
| iOS bundle ID | `org.churchofuganda.youth` (was `com.example.couYouthMobile`) |
| iOS purpose strings | Face ID, Camera, Photo Library, Microphone |
| iOS push | `Runner.entitlements` (`aps-environment`) + `remote-notification` background mode |
| Encryption export | `ITSAppUsesNonExemptEncryption = false` |
| Account deletion | Profile → Delete account → `DELETE /api/v1/me` |
| Privacy policy | Linked from Profile and sign-up (`AppConfig.privacyPolicyUrl`) |
| API | `https://couyp.kemmytech.com/api/v1` (override with `--dart-define=API_BASE_URL=...`). Installed apps can be moved to another address from Admin > Settings > Mobile App; they switch only after the new address answers `/branding`, and fall back to this built-in address if a saved one stops answering. |
