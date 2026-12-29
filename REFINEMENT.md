# ResQ local refinement and release gates

## Baseline and scope

`BUG_REPORT.md` and `IMPLEMENTATION_PLAN.md` are historical. The installed Flutter
dependencies resolve without a client secret asset. Smart Scan is optional or a
sample in preview. The existing SOS process reviews the report first, saves a
stable ID to a durable outbox, uses a fresh approximate fix only by request, and
retries while the app runs. Firebase rules enforce ownership. Android uses
SQLite and the web preview uses IndexedDB. Existing emulator checks do not
establish production readiness.

The local Home now prioritizes the Android dialer for India 112, SOS reports,
trusted-contact sharing, offline preparedness and isolated practice. Network
status describes device connectivity. Location is checked by request. Nearby
delivery and staffed response remain unavailable. The nearby transport has
direct peer code but lacks a verified SOS receive, display, acknowledgement
and forward workflow. Simulation stays isolated.

The readiness screen shows report IDs and device sending states. Firestore
record storage and final attachment sync may confirm at different times. Stable
paths support retries, and the inbox shows the number of attachments listed
against the count in the report. Older records may lack an expected count.
Retries respect the existing backoff, eight-attempt limit and 24-hour window.
Expired and exhausted items remain on device. App closure stops automatic retry.

The owner view reads receipts from a separate Firestore collection whose writes
require the responder custom claim. A cached or pending receipt cannot be shown
as confirmed. This preview allows the trusted test role to review the project's
reports and exposes recent reports only (50). The role has no institution
boundary yet. Do not use this model for multiple independent response teams in
one project without team-scoped access. The inbox lists attachment metadata.
Attachment viewing and operator deletion are separate work.

Community uses signed-in local Firebase data. Nearby places use the configured
map lookup and depend on connectivity. Echo requires a reachable AI backend.
A local model can handle preview prompts, and the optional OpenAI route needs a
server-only key. Echo cannot establish emergency status. Voice, translation,
Smart Scan and conflict alert samples in local preview are labeled simulations.
Preparedness text is bundled offline and awaits local expert review. [India 112 ERSS](https://www.police.sikkim.gov.in/visitor/erss) [Earthquake preparedness](https://www.dgfscdhg.gov.in/earthquakes)

## Android release setup

1. Choose a permanent application ID under an organization-controlled namespace
   before the first Play upload. Set `resqApplicationId` in the user's Gradle
   properties and register the same ID for Firebase Android. The debug preview
   keeps its existing isolated application ID.
2. Generate an upload key with `keytool -genkeypair -keystore resq-upload.jks
   -alias resq-upload -keyalg RSA -keysize 2048 -validity 10000`. Keep the key
   outside the repo and maintain a secure backup. In the ignored
   `android/key.properties`, set `storeFile`, `storePassword`, `keyAlias` and
   `keyPassword`. Use an absolute path with forward slashes for `storeFile`.
   Enroll in Play App Signing and register the upload certificate. Configure
   Firebase fingerprint settings for the Play signing certificate as needed.
3. Configure production Firebase outside the local demo. The checked-in Android
   manifest previously carried a Maps API value. Assess it in the provider
   console, rotate if exposed or unnecessary, and restrict any replacement to the
   Maps SDK for Android, the intended package and signing certificate. Provide the
   replacement privately as `resqMapsApiKey` when Maps is needed.
4. Verify the current Play target policy before submission. For the December
   2026 check, Android 16 (API 36) is the baseline for new phone apps and updates.
   The installed Flutter SDK defaults to target API 36. Choose a new version code
   for each Play upload, review the ResQ launcher icon and app label, and check the
   merged release permissions for location, camera, video audio and dependencies.
   [Play target API policy](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-GB_ALL) [Flutter Android release guide](https://docs.flutter.dev/deployment/android)
5. Run `flutter build appbundle` without preview defines. Validate
   `build/app/outputs/bundle/release/app-release.aab` with `bundletool validate
   --bundle <path>`, verify the upload signature with `jarsigner -verify <path>`,
   and test the Play-distributed build on two phones. Complete the public privacy
   policy, Data safety answers, app access instructions, account deletion web
   link, applicable Play testing requirements, and store assets. [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756) [Play account deletion](https://support.google.com/googleplay/android-developer/answer/13327111)

## Two-Android-phone acceptance checklist

- Use fictional reports, a dedicated test project or emulator, one ordinary
  account on each phone initially, and a low-end device or large-text setting.
  Confirm TalkBack reading order, touch targets, scrolling and back navigation.
- On each phone, open India 112 and verify the dialer displays 112. Exit before
  placing the call. Try on a device without an available dialer if possible.
- Deny location, camera and microphone permissions. Verify reporting without
  location and sharing without media still work. Grant location only for an
  explicit request. Verify approximate coordinates appear in the review and
  removing the location excludes them from the share.
- Choose a test recipient in the system share sheet and cancel once. Check that
  the app never reports delivery. Open preparedness in airplane mode and
  finish and exit practice. Confirm Firebase records did not change.
- Submit a fictional report offline with test media. Force-stop and restart,
  then reboot. Confirm the same report ID persists, the other ordinary account
  cannot read it, and retry after reconnect creates one report with stable
  attachment paths. Interrupt one upload and check the inbox counts until retry
  finishes. Exercise the exhausted state with the accelerated test harness.
- Use the authorized test account on phone two to mark seen and then acknowledge.
  Confirm phone one displays only verified server receipts. Repeat taps, revoke
  the role and refresh the token, and confirm write denial after sign-out.
- Turn off access to map and AI services to verify failure text. Confirm the
  privacy request records at most one request and leaves completion pending.

## Separate responder operations checklist

1. Run the local Firebase preview as in the README. Create two separate fictional
   preview email accounts. For a local-only claim, run this PowerShell command
   with the test responder UID from the Auth emulator UI. The URL must stay on
   loopback. The authorization header is the Auth emulator's local admin token.

   ```powershell
   $responderUid = '<test responder UID>'
   $claimBody = @{ localId = $responderUid; customAttributes = '{"responder":true}' } | ConvertTo-Json -Compress
   Invoke-RestMethod -Uri 'http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/projects/demo-resq-local/accounts:update' `
     -Method Post -Headers @{ Authorization = 'Bearer owner' } -ContentType 'application/json' -Body $claimBody | Out-Null
   ```

   Sign out and back in on the responder account, open **Test responder inbox**
   from the drawer, and run the two-device receipt checks. Use
   `customAttributes = '{}'` and refresh or reauthenticate to revoke the local claim.
2. Before a pilot, designate the institution, response boundaries, on-call staff,
   hours, backup and official escalation. Establish who can view reports and handle
   their data. Verify deployed rules and project configuration independently.
3. For a real test environment, grant the claim to individually verified accounts
   with Firebase Admin SDK `setCustomUserClaims` from a trusted operator environment.
   Preserve existing claims where appropriate. Establish role expiry, account
   suspension and auditing. Test revocation after token refresh. Do not give test
   or shared credentials to the public. [Firebase custom claims](https://firebase.google.com/docs/auth/admin/custom-claims)
4. Run supervised fictional drills with an operator. Test loss of connectivity,
   attachment delays, after-hours behavior, duplicate reports, unacknowledged
   reports and fallback communications. Agree on response time and who monitors
   the inbox. Publish only capabilities and coverage actually tested.

## Local verification

| Check | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-warnings --no-fatal-infos` | Completed without analysis errors. Lint warnings and notices remain. |
| `flutter test --no-pub` | 13 passed. |
| `dart tool/verify_outbox.dart` | 13 passed, including persisted backoff, owner isolation, expiry and poor or stale GPS. |
| `npm.cmd --prefix build/rules-check test` | Nine passed on isolated Firebase emulators after copying the current suite from `tools/rules-check`. The test Auth emulator also issued a responder claim after sign-in. |
| `node --test tool/preview_ai.test.cjs` | Passed with the local and generated response paths tested by fixtures. The running preview reports a configured local model. OpenAI is unconfigured. |
| `flutter build web --no-pub --dart-define=RESQ_LOCAL_PREVIEW=true --no-web-resources-cdn --no-wasm-dry-run --pwa-strategy=none` | Built and served at `http://localhost:8082/mobile`. Confirmed HTTP 200 and the new emergency labels in the served bundle. |
| `flutter build apk --debug --no-pub --dart-define=RESQ_LOCAL_PREVIEW=true` | Built, installed, and launched on the Android test emulator. The OS resolves the dialer intent. The two-phone steps remain pending. |
| `gradlew.bat :app:preReleaseBuild` | Confirmed refusal without a permanent application ID. With a synthetic ID, confirmed refusal without an upload key. |

## Readiness

The local preview is for fictional demos. Before any closed pilot, verify the
two-device workflow, private team scope and staffing, privacy decisions and the
deletion process. A public release also requires production backend testing,
reviewed preparedness content, signed release validation and Play review.
