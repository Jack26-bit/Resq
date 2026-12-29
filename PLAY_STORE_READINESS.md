# ResQ release readiness

This change is a review candidate, not a production-ready emergency dispatch app.
The app offers disaster information, user-initiated SOS reports, nearby peer
communication, local trusted-contact information and optional assisted tools.
It must not promise responder reception, rescue, or emergency-service dispatch.

## Before Android internal testing

- [ ] Confirm a unique production application ID, version name/code, supported
  Android versions and target SDK against the Play Console requirement.
- [ ] Configure release signing and upload key securely outside source control;
  the checked-in Gradle release task currently signs with the debug key.
- [ ] Supply the correct staging/production `google-services.json` through an authorized local build configuration; it is not in this checkout.
- [ ] Build signed AAB, run lint and widget tests, and test a clean install and
  upgrade on representative physical devices.
- [ ] Confirm Firebase anonymous auth, Firestore rules/indexes and Storage rules
  in staging. Do not enable broad public reads. Test owner, other device,
  responder and signed-out access. Do not submit real emergencies.
- [ ] Restrict API keys and move secret credentials server-side; do not embed
  privileged Gemini, messaging or voice service secrets in a distributed client.
- [ ] Verify phone dialer opens without automatically placing a call; confirm
  user can remove their local contact. Check backup behavior on Android and
  decide whether local contact storage should be encrypted or excluded from backup.
- [ ] Test airplane mode, GPS denial, photo/video denial, process restart,
  restoring connectivity, one report per ID, partial media retry, and
  physical-device mesh reception separately. Queue empty is not a receipt.
- [ ] Verify maps show real, authorized data only; label sample resources and
  simulated locations as such. Audit other AI, radio and disaster features for
  functionality, clear limitations, and false success/status displays.

## Before publishing

- [ ] Map actual data collected, stored, transmitted, retained, deleted and
  shared by app and third-party SDKs to the Data safety form. In particular:
  location, SOS text, optional images/video/audio, account/device identifiers,
  and peer communication. Do not infer actual processing from README claims.
- [ ] Publish a privacy policy and make it accessible in app. Explain local
  contact storage, consent, Firebase ownership and deletion, retention,
  permission denial and nearby peer-sharing limitations. If accounts can be
  created, verify account/data deletion requirements and implement the flow.
- [ ] Request only core permissions at the point of use. Review location, camera,
  microphone, Bluetooth/Nearby and internet permissions and Play declarations.
- [ ] Review health and emergency function policies, avoid diagnostic claims,
  and state that users should contact official services directly.
- [ ] Prepare honest screenshots, listing, content rating, support channel,
  staged testing and rollout plan. Complete the Play Console review yourself.

Official guidance:
- https://support.google.com/googleplay/android-developer/answer/10787469
- https://support.google.com/googleplay/android-developer/answer/16558241
- https://support.google.com/googleplay/android-developer/answer/16679511
