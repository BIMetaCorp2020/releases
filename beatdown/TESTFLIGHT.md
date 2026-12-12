# Shipping Beatdown to TestFlight

The project is prepared up to code signing. Signing team is deliberately unset.

Already configured: display name `Beatdown`, bundle ID `com.beatdown.app`, version `1.0.0` build `1`,
iPhone only, portrait only, iOS 15.0 minimum, `ITSAppUsesNonExemptEncryption = NO`,
`PrivacyInfo.xcprivacy` (UserDefaults, reason CA92.1, no tracking), app icon.

One permission: the microphone, asked only if a player switches on **Record my verses** in Settings
(`NSMicrophoneUsageDescription` is set). In App Store Connect's privacy questions, recordings are
not collected: they stay on the device.

The home screen widget needs a target added in Xcode first; see [WIDGET.md](WIDGET.md). The app
builds and ships fine without it.

## You need

- A Mac with Xcode and CocoaPods, plus Flutter stable (built with 3.50.3)
- An Apple Developer Program membership
- An app record in App Store Connect whose bundle ID matches the project

## Steps

1. Fetch dependencies and check the project.

   ```sh
   cd beatdown
   flutter pub get
   flutter analyze
   flutter test
   ```

2. Run it once on a Simulator. The first run also generates `ios/Podfile` and installs pods.

   ```sh
   open -a Simulator
   flutter run
   ```

3. Set the signing team.

   ```sh
   open ios/Runner.xcworkspace
   ```

   In Xcode: **Runner** project > **Runner** target > **Signing & Capabilities** > tick
   **Automatically manage signing** and choose your **Team**.

4. If `com.beatdown.app` is not available to your team, change **Bundle Identifier** on the same tab
   (and on the **RunnerTests** target, which uses `<bundle id>.RunnerTests`).

5. Register the bundle ID and create the app: App Store Connect > **Apps** > **+** > **New App** >
   iOS, name, the bundle ID from step 4, any SKU.

6. Build the archive.

   ```sh
   flutter build ipa --release
   ```

   Output: `build/ios/ipa/*.ipa` and `build/ios/archive/Runner.xcarchive`.

7. Upload. Either:

   - Xcode: `open build/ios/archive/Runner.xcarchive` > **Distribute App** > **TestFlight & App Store** > **Upload**, or
   - drag `build/ios/ipa/*.ipa` into the **Transporter** app and press **Deliver**.

8. In App Store Connect > your app > **TestFlight**, wait for processing (usually 5 to 30 minutes),
   then add testers. Internal testers can install straight away; external testers need the
   one-off Beta App Review.

## What is sample data

Find Online, the Inbox, Community cups and the Account panel in Settings run on built-in sample
data and are labelled SAMPLE DATA in the app. There is no server: no real opponents, votes,
accounts or push notifications yet. Report and Block are stored on the device only. Before a
public release with real players, user-generated audio needs server-side reporting and moderation
to pass App Review (guideline 1.2).

## Next builds

Every upload needs a new build number. Bump the part after `+` in `pubspec.yaml`
(`version: 1.0.0+2`) or pass `--build-number`:

```sh
flutter build ipa --release --build-number 2
```

## Regenerating assets

```sh
python3 tools/generate_loops.py        # battle loops (needs numpy)
python3 tools/generate_sfx.py          # sound effects
python3 tools/fetch_fonts.py           # bundled fonts
dart run flutter_launcher_icons        # app icon from assets/icon/icon.png
```
