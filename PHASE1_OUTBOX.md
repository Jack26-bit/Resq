# Phase 1 outbox foundation — review candidate
Base: existing draft PR #5 head 99c14ab38575dbec1d1d2a94068b9adf42e2ba3a. This follow-up does not merge or deploy.

Default startup uses only an isolated in-memory fictional demo (Phase 0). Experimental mode requires build-time opt-in and separate confirmation; use only authorized test Firebase configuration. Nearby transport and model/provider integrations are disabled pending later phases. The default demo does not exercise the real outbox or claim measured delivery.

The existing Android/iOS SQLite queue table stores a versioned envelope under the immutable report ID; desktop uses existing preferences and browser uses IndexedDB. No destructive schema migration. Owner UID is mandatory for new reports; unknown or malformed legacy contents remain quarantined, never assigned to another user. Previously owner-bound reports omit legacy exact coordinates and expire based on existing creation time. The visible state count scopes ordinary records to the active UID. Persist retry attempt and due time before network operation; max 8 attempts, exponential 30-second starting backoff, 24-hour expiry. Expired and exhausted items remain on device; they are not treated as delivered. Stable cloud document ID and attachment paths preserve retry identity. Cloud persistence marker strips detailed local payload only after completed provider operations; does not mean responder receipt or dispatch. A synchronous sign-out check precedes network and attachment writes, but actual concurrent provider behavior still requires emulator tests.

The SOS screen defaults to GPS omitted; explicit refresh and approximate opt-in, stale/poor fixes omitted at review and again before local save. Separate user review/confirmation is required; cancel makes no local save. Real peer sharing is disabled pending validated transport. Draft form is in memory, not restart-persistent before confirmation. Attachment/base64 flow remains existing experimental implementation, requires actual storage validation; no billing/hosted changes were made.

## Executed evidence
- Dart 3.14.5: `dart tool/verify_outbox.dart` passed 13 deterministic checks (serialization/restart simulation, ownership, sign-out, retry persistence, expiry, cloud marker, legacy quarantine, approximate/stale/poor GPS).
- `dart analyze lib/services/sos_outbox.dart tool/verify_outbox.dart`: no issues.
- Changed Dart source parsed/formatted; package lint include warning because Flutter dependencies unavailable. This is not full Flutter analysis.
- `node --check tools/rules-check/rules.test.mjs`, JSON parse, and `git diff --check` passed.
- New widget tests and local emulator harness authored, not executed. No working Flutter/Android SDK or Firebase CLI here. No device, live provider, browser or Android artifact verification.

## Remaining release blockers
- Run Flutter pub get/analyze/test/web build; verify narrow entry and provider/deep-link isolation, actual SQLite restart/kill with synthetic fixtures on Android/iOS, backoff/expiry and owner switch, actual browser IndexedDB blocked/open retry and malformed row isolation. The browser open failure cache is fixed; corrupted outer wrapper isolation remains unresolved. Confirm no local loss on crash, safe owner transitions, attachment partial retry, and retention/delete policy. Draft persistence, per-record history UI, actual peer ACK and multi-hop proof are later work; no simulated behavior is evidence of physical delivery.
- Run local demo emulator only: `npm --prefix tools/rules-check install` then `firebase emulators:exec --project demo-resq-local --config firebase.phase1-test.json --only auth,firestore,storage "npm --prefix tools/rules-check test"`. Use fictional test accounts and reports. The suite uses separate loopback ports (29099, 28080, 29199) to preserve the running preview; covers local auth, stable report-ID idempotency and selected Firestore and Storage permissions. Partial upload recovery and device tests remain separate checks.
- Existing dependency lock resolution/CI and physical Android/Play validation remain pending. Do not ship this review candidate.


## Android Phase 1 walkthrough (local demo, no real data)

For the automated checks, start the isolated Firebase emulators with
`firebase.phase1-test.json`. Run the browser data-path test with
`flutter test --platform chrome --dart-define=RESQ_FIREBASE_TESTS=true test/firebase_web_smoke_test.dart`.
For the Android integration test, route the test emulator's ports to the
isolated Windows ports and run the Flutter test target:

```powershell
adb -s emulator-5554 reverse tcp:19099 tcp:29099
adb -s emulator-5554 reverse tcp:18080 tcp:28080
adb -s emulator-5554 reverse tcp:19199 tcp:29199
flutter test integration_test/firebase_app_test.dart -d emulator-5554 --dart-define=RESQ_LOCAL_PREVIEW=true
```

The automated tests exercise Firestore SDK network toggling. The walkthrough
below is the separate test for physical connectivity changes and process restart.

Local verification passed on an Android API 35 emulator. The app created a
fictional account and profile, queued an SOS while Firestore networking was
disabled, and observed one server-confirmed report after reconnecting. The same
test uploaded and retrieved a fixture image through the outbox and confirmed
that a second account could access neither the report nor its attachment.

Use the isolated Android debug APK documented in README and keep the existing
preview's three emulators running. On the test emulator, create two fresh
`phase1-<unique>-a@example.test` / `phase1-<unique>-b@example.test` accounts
via the app UI with the fixed fictional password `ResqFixture2026!`. Sign out,
then sign in as A. Force-stop and reopen the debug preview and confirm A's
session is restored before continuing. Do not clear app data.

- With the test Android emulator offline (disable both its Wi-Fi and mobile
  data; do not change network settings on a real personal phone), create one
  fictional report with description `PHASE1-<unique>`, no GPS and no attachment.
  Review and confirm the local save; check the Emergency card & SOS queue.
- Run the server assertion from Windows while Android is still offline:
  `node tool/verify_android_report.mjs before <A-email> <B-email> PHASE1-<unique>`.
  It must show zero owner-visible server reports.
- Force-stop the isolated app (`adb shell am force-stop
  com.example.resqnet_ai.localpreview`), launch it again without clearing
  storage, and confirm both the restored account and one queued report.
- Re-enable the test emulator network, let retry complete, and verify the
  owner report list shows one server snapshot. Run the same server assertion
  with `after`; it requires exactly one matching report and second-account
  read, query and update denial. Retry again and run the assertion once more.
- Sign out A, sign in B, check the UI reports and local queue are empty, then
  sign out B and restart to check the login screen. Record the device/OS,
  observed results, and any failures. Only mark device coverage when run on
  Android; the separate rule suite is not a native app test.
