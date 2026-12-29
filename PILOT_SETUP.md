# ResQ Android pilot

The Android pilot is for invited participants and one organization’s responders. Pilot reports are saved on the phone, sync to your Firebase project, and can be acknowledged from the responder inbox. Use fictional data for acceptance drills. Urgent help in India is available through the separate **Dial 112 (India)** action, which opens the phone dialer.

## Configure Firebase

1. Use a dedicated Firebase project for the pilot. Create the default Firestore database and a Cloud Storage bucket. Enable email/password authentication and create each invited account in Firebase Auth. Keep anonymous authentication disabled for this project.
2. Register your Android package with Firebase. Use the same package for `resqApplicationId` in your user Gradle properties. Run `flutterfire configure --project YOUR_PROJECT_ID --platforms android --android-package-name YOUR_ANDROID_PACKAGE` to update `lib/firebase_options.dart` and obtain `android/app/google-services.json`. The compiled app checks that the configured Firebase project matches `RESQ_PILOT_PROJECT`.
3. With an authorized Firebase CLI account, deploy Firestore rules and indexes. Deploy Storage rules after creating the default bucket on the Blaze plan. If prompted, allow Cloud Storage Rules to read the default Firestore database so the upload can check the parent report.

   ```powershell
   firebase deploy --project YOUR_PROJECT_ID --only firestore:rules,firestore:indexes
   firebase deploy --project YOUR_PROJECT_ID --only storage
   ```

4. Install the backend dependencies with `npm.cmd ci --prefix functions`. Run the role command from an operator terminal with Application Default Credentials authorized to manage Firebase Auth for this project. Copy each account’s UID from Firebase Authentication.

   ```powershell
   node functions/set-pilot-role.cjs YOUR_PROJECT_ID PARTICIPANT_UID member
   node functions/set-pilot-role.cjs YOUR_PROJECT_ID RESPONDER_UID responder
   ```

   Members can use community features and see their own reports. Responders can review all pilot reports in this project. Use `remove` to remove pilot and responder access. Ask the user to sign out and back in after a role change. Previously issued ID tokens may retain the old role until they expire. [Firebase custom claims](https://firebase.google.com/docs/auth/admin/custom-claims) · [Firebase Storage Rules with Firestore](https://firebase.google.com/docs/storage/security/rules-conditions#enhance_with_cloud_firestore)

## Add the OpenAI key

Set `OPENAI_API_KEY` as a Firebase Functions secret. The CLI prompts you to paste the key. The phone receives only Firebase configuration.

```powershell
firebase functions:secrets:set OPENAI_API_KEY --project YOUR_PROJECT_ID
firebase deploy --project YOUR_PROJECT_ID --only functions:echo
```

Deploying the function requires a billing-enabled Firebase project. The function uses `asia-south1` and defaults to `gpt-5.4-mini`. To use a different model available to your OpenAI project, set `OPENAI_MODEL` in `functions/.env.YOUR_PROJECT_ID` and redeploy the function. Add `--dart-define=RESQ_PILOT_ECHO=true` to the Android build to expose the opt-in OpenAI switch. Built-in preparedness guidance works offline. [Firebase Functions secrets](https://firebase.google.com/docs/functions/config-env#store_and_access_sensitive_configuration_information) · [OpenAI Responses API](https://platform.openai.com/docs/api-reference/responses)

## Build and install

Use a private signing key with a stable package ID for the installed pilot. Configure `android/key.properties` using the [Android signing setup](REFINEMENT.md#android-release-setup). Build a signed APK and install it directly on the pilot phones. The Android reports screen and nearby directory open Google Maps through Maps URLs and require no Maps key.

```powershell
flutter build apk --release --dart-define=RESQ_PILOT_PROJECT=YOUR_PROJECT_ID --dart-define=RESQ_PILOT_ECHO=true
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Add `-s DEVICE_SERIAL` after `adb` when more than one device is connected. Omit the Echo define if you are using built-in guidance only. [Maps URLs](https://developers.google.com/maps/documentation/urls/get-started)

## Acceptance before handoff

- Sign in as two members and one responder. Confirm an uninvited account is denied. Confirm the second member cannot read the first member’s reports or media, and cannot write receipts for any report.
- Open the dialer and confirm it shows 112. Close it before dialing. Try denied permissions, trusted-contact sharing, and starting practice without a network connection.
- Create a fictional SOS with an optional photo while offline. Force-stop the app, reopen, reconnect, and confirm that one report with the same ID syncs. Confirm the responder can mark it seen and acknowledge it, and both receipt states appear on the reporting phone. Check retry after an interrupted upload.
- Post and close a community request with one account. Use the other account to offer and withdraw help. Confirm the safety feed labels posts as community information. Open a place search and a saved report location in Maps.
- Run Smart Scan with a camera photo and a gallery photo on Android. Check denied permissions and an image that cannot be opened.
- For a relay drill, disconnect three Android phones with Google Play services from the Internet while leaving Wi-Fi and Bluetooth enabled. Make phones A and C visible. On B, find and pair with both phones, checking each pairing code on both screens. Enable relay on B. Send a fictional chat and a fictional nearby SOS from A and confirm each appears once on C. Disable relay on B and confirm the next message stops there. Also try the nearby alert action after saving a fictional SOS. It starts an editable, category-only draft. Sending requires a separate confirmation. The relay is foreground-only, supports up to four direct peers per device and limits messages to three links. The SOS report and attachments still follow the separate Firebase queue. [Nearby Connections pairing](https://developers.google.com/nearby/connections/android/manage-connections) · [Cluster strategy](https://developers.google.com/nearby/connections/strategies#cluster)
- Send a fictional Echo prompt with the OpenAI switch on. Try again with connectivity disabled and the switch off. Verify the responder operating hours, retention policy, and account deletion process with the organization before using real reports.
