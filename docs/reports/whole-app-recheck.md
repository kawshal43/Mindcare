# Whole-app recheck - 7 December 2026

Fresh review of the student, counsellor and admin apps, shared packages, Firebase callables and Firestore rules. Baseline: `edcbe1c`. Final code: `7dc664a`. All browser records and test identities were synthetic. Gemini remains deferred.

## Fixes

| Change | Files and behavior | Commit |
| --- | --- | --- |
| Mood save selection | Student mood screen and a delayed-save regression test. Mood controls stay fixed until the pending save finishes, so the displayed score matches the submitted score. | `774bdcd` |
| Home journal mood link | Student journal screen and journal/form/resource tests. New entries wait for the owner's saved mood stream, offer retry after load failure and preserve existing entry moods during edits. Account and service changes ignore late results. | `f60ac9c` |
| Resource save confirmation | Admin app, resource screen and resource tests. Add/edit forms await confirmed saves, retain failed drafts and publication settings, and prevent duplicate submissions. Closing a pending form does not cancel a submitted write. | `5c747e0` |
| Password session renewal | Shared auth service, admin auth/dialog and seven source/test files. After changing a password, reauthenticate with the new credential; if that fails, explain the partial success and sign out only the same owner. | `7dc664a` |
| Revoked clinical sessions | Backend session guard, access/profile/provisioning/device/status helpers, Firestore rules and regressions. Old sessions cannot regain clinical access after disable/re-enable. New and recovered profiles receive a server-owned cutoff; re-enabling preserves the greatest cutoff. | `ffbe128` |

No dependencies, folder structure, architecture or public Dart interfaces were changed.

## Flutter and Dart results

| Target | Tests passed | Analysis | Emulator web build |
| --- | ---: | --- | --- |
| Student | 163 | 33 Material deprecation infos; no warnings/errors | Passed, 51.5 seconds |
| Counsellor | 135 | 33 Material deprecation infos; no warnings/errors | Passed, 48.2 seconds |
| Admin | 91 | 23 Material deprecation infos; no warnings/errors | Passed, 36.9 seconds |
| mindcare_core | 19 | Clean | Not applicable |
| mindcare_data | 44 | Clean | Not applicable |
| mindcare_ui | No tests present | Clean | Not applicable |

The final pass contains **452 passing Flutter/Dart tests** after the password follow-up. The earlier first pass contained 443. Focused reruns are not counted again. Formatting checks passed for all six targets. The table records the first emulator release build timings. The first three fresh builds were produced at each app's `build/recheck-web`; the existing served build directories were preserved during those checks. The final emulator debug builds also passed: student/counsellor in 53.7 to 54.6 seconds and admin in 37.0 seconds, at each app's `build/recheck-debug-web`. These debug artifacts then replaced the local previews. Material infos come from the installed Flutter 3.50.1 SDK and remain an upgrade follow-up.

The app analyzer commands report only the existing Material infos; the ordinary command can exit 1 for infos. Shared package analysis is clean.

Run `flutter test`, `flutter analyze` and `dart format --output=none --set-exit-if-changed lib test` inside the relevant target. Build local emulator browser targets with `flutter build web --debug --dart-define=USE_FIREBASE_EMULATORS=true`.

## Backend results

Fresh isolated verification of the security fix passed 64 standalone Node tests, 44 Firestore rules tests, 55 helper integration tests, 18 actual HTTP/trigger checks, 6 dedicated counsellor provisioning tests and 6 dedicated account-status tests: **193 backend checks** across separate suites. The helper breakdown is profile 9, messaging 7, risk alerts 7, clinical push 12, sessions 9 and admin notifications 11.

The actual session regression signs in owned synthetic identities, disables and re-enables the student through the real callable, and checks the original token against clinical HTTP, direct journal reads and device cleanup. The revoked token receives HTTP 401 and Firestore 403 after re-enable; fresh sign-in receives 200. A current disabled-owner session can still unregister a device. Password-change tests check actual Auth revocation and new-credential sign-in. Tests use alternate ports and temporary source copies whose production JavaScript/rules hashes match the working source; no fixtures cleared the running browser demo.

## Fresh browser checks

The browser used its own headless Chrome profile, separate origins for each role and newly owned `.test` accounts. The original demo was not reseeded during the first workflow checks.

- Student registration retained its Auth identity after an initially unavailable callable; the profile-completion retry reached Home once Functions loaded. Existing Auth data was not cleared to recover registration.
- Admin provisioned a new counsellor. The counsellor signed in and changed availability to on duty; the student could select that counsellor.
- A student message and counsellor reply arrived in both interfaces. The synthetic `demo review` marker produced an assigned alert. The counsellor opened the linked message, acknowledged the alert and marked it reviewed with a synthetic review note.
- Student saved Great (5/5), opened Journal directly from Home and saved an entry. Empty entries were rejected. An Admin SDK assertion on only that owned journal confirmed stored mood index 4. Reloading preserved both the Great history entry and journal link as Mood 5/5.
- Admin rejected an HTTP resource link, saved an HTTPS resource, published it, changed it back to draft and republished it. Student search displayed the published item; the draft was hidden. The published resource returned after republishing. No external link or support phone action was launched.
- Student requested a campus session for 8 December 2026 at 09:00 Sri Lanka time. Counsellor confirmed it with meeting instructions. Student showed Scheduled and Campus. The counsellor calendar and owned-record assertions confirmed the time/mode/instructions, private summary and separate follow-up plan.
- Admin inbox showed the account and resource updates. Enabling the admin device preference reported that device delivery is unavailable in the emulator; no real FCM delivery is claimed.
- Admin disabled only the owned student account. The disabled screen replaced protected content. Re-enabling did not restore protected access to the old session; profile/status reads remain available. A fresh sign-in is required, as documented in the backend guide.

Evidence: [mood history and linked journal](../../evidence/whole-app-recheck/student-mood-and-journal.png), [saved counsellor note](../../evidence/whole-app-recheck/counsellor-saved-note.png), [published admin resource](../../evidence/whole-app-recheck/admin-published-resource.png), [disabled account gate](../../evidence/whole-app-recheck/student-disabled.png).

## Local test setup observations

A Windows cold start exceeded the default Functions discovery window: the overall emulator reported readiness while callables returned 404. Reloading the unchanged entry point recovered exports without clearing Auth or Firestore. The root startup instructions now set `FUNCTIONS_DISCOVERY_TIMEOUT=45` and require callable initialization before testing.

Six duplicate old/new app tabs initially delayed local Firestore streams and one resource write. Closing only the redundant tabs in the separate QA browser restored updates. The acknowledged write and published student resource were checked afterwards; no resource timeout or retry logic was invented, since a timeout does not cancel an already submitted write.

The final reload/sign-in investigation found a current FlutterFire web initialization limitation: emulator release builds can restore a persisted user before emulator configuration, contact live Auth with the synthetic identity and then silently reject the late emulator connection. The installed SDK's early emulator reconnect runs only in debug mode. After rebuilding with `--debug`, the student browser signed in, reloaded with its login intact, and recorded only local Auth traffic to port 9099. A separately owned synthetic account changed its password through the student UI, then successfully saved a mood through the guarded real callable and reloaded again without a live Auth request. The local build instructions now require `--debug`; no SDK cache patch, dependency update or custom JavaScript authentication layer was added. The [upstream issue](https://github.com/firebase/flutterfire/issues/18689) records the related reload behavior.

The final counsellor and admin debug previews also passed sign-in and persisted-login reload checks. Their recorded Auth destinations were local port 9099, with no live Auth request. The student and counsellor previews remain on ports 8301 and 8302.

During the final checks an external tool-session interruption stopped the browser, static servers and both emulator suites. Logs ended abruptly, and the isolated cleanup audit contained only its recorded test-process descendants. No reset command or demo-wide fixture cleanup was issued. No original export existed, so earlier in-memory demo data was lost. The original ports were restored using the checked builds, the restarted Auth/profile collections were verified empty before seeding the six synthetic accounts, and export on exit was enabled. The four screenshots and completed test results above were preserved.

The restored demo was exported successfully to `%TEMP%\mindcare-backend-tools\whole-recheck-verified-export`. This is a local synthetic-data backup, outside Git. It can be passed to the Firebase CLI's `--import` option on a later emulator start. The earlier in-memory records could not be recovered from that new export.

## Remaining boundaries

This is local web verification, not live deployment approval. Real email verification/reset delivery, browser push, another-PC hosting and native platform checks remain unverified in `mindcare-dev-9e7f4`. Gemini is intentionally unfinished. Follow the [live handoff](live-web-verification.md).

The private revocation cutoff remains backwards compatible with missing fields. Existing live profiles need deliberate synchronization from actual Auth metadata before relying on rules-based revocation. Out-of-band password changes or manual revocation also require that metadata synchronization for direct Firestore access. Callables check current Auth independently. See [clinical session revocation](../../backend/firebase/README.md#clinical-session-revocation).

Code and tests were developed with OpenAI Codex assistance and need team review and understanding before the viva.
