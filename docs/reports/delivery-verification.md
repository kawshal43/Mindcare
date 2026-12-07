# Windows demo delivery verification

Checked on 7–8 December 2026, Sri Lanka time, on branch `kawshal/AiImpl`. Target: another Windows laptop with internet access. The attached `AGENTS(1).md` and repository instructions were read; no dependencies, shared Dart interfaces or application architecture were changed.

## Application and backend checks

| Check | Actual result |
| --- | --- |
| Student app, full `flutter test` | 163 passed |
| Counsellor app, full `flutter test` | 135 passed |
| Admin dashboard, full `flutter test` | 91 passed |
| Shared core/data package tests | 63 passed |
| Backend `npm.cmd --prefix backend/functions test` | 78 passed, no Gemini key or provider requests needed |
| Isolated Gemini worker and Firestore rules suite | 60 passed: 15 worker and 45 access-rule tests |
| Actual HTTP/trigger delivery suite | 8 passed, including real Gemini calls |
| Freshly extracted backend with freshly installed dependencies | Passed preparation, six seeded accounts, data preservation on repeated preparation, sign-in and an authenticated mood save |
| Debug emulator web builds | All three apps built successfully |
| Dart formatting | All three apps and shared packages passed with 0 changes |
| Workspace `flutter analyze --no-fatal-infos` | Exit 0; 89 existing informational Material-import deprecations, no errors or warnings |
| JavaScript syntax, PowerShell parsing, Git whitespace checks | Passed |

The 598 automated application/backend tests include synthetic student registration, duplicate-account rejection, invalid-password rejection, profile-completion retries, admin-only counsellor provisioning, role sign-in, conversations/replies, generic notifications, alert acknowledgement/review, daily mood replacement, private journals, draft/published resources, session scheduling, private notes, disabling/re-enabling access and password reset action codes. Widget tests use injected services; the eight delivery cases use actual local Auth, Firestore, Functions and HTTP requests. They are not evidence of real email or device-push delivery.

The isolated delivery test uses project `demo-mindcare-delivery`, Auth port 9199, Firestore 8180 and Functions 5101. Gemini tests and rules fixtures run separately so their database resets cannot affect the normal demo. No production Firebase resources were changed or deployed.

## Real Gemini checks

The key is saved only in the ignored `backend/functions/.secret.local`; the local configuration now enables `gemini-3.5-flash-lite` for the seeded synthetic student. The model-list request succeeded. The older `gemini-2.5-flash-lite` was listed but rejected for this key, with the provider directing requests to the newer model. The configuration was updated before the successful checks.

`npm.cmd --prefix backend/functions run gemini:smoke` made six real provider requests. Ordinary text, distress, negation, a fictional quotation, instructions embedded in a message and a safety-concern example all matched the expected review/no-review result. Response times ranged from 0.86 to 8.77 seconds. This is a six-example smoke check, not a clinical accuracy study or a guarantee of future results.

The actual Firebase-trigger test sent one ordinary and one distress message through authenticated Firestore HTTP writes. Both `geminiProcessing` records completed successfully, rather than using a failure fallback. The distress example produced a Gemini reason for the assigned counsellor; the ordinary example created no alert. Unauthorised clients could not read the processing records. No real student information was used.

## Packaged web checks

The compiled apps were served from the demo package on separate temporary QA ports. Chrome browser automation completed:

- Student sign-in and persisted-login reload.
- New synthetic student registration and persisted-login reload.
- Counsellor sign-in and persisted-login reload.
- Admin sign-in and persisted-login reload.

The recorded Auth destinations remained local emulators; no live `identitytoolkit.googleapis.com` or `securetoken.googleapis.com` authentication request occurred. Fifteen static-server checks passed across all three packaged apps: index and JavaScript responses, missing files, path traversal rejection and unsupported methods.

## Portable handoff

`scripts/demo/Build-Demo.ps1` copies only the built apps, required backend sources/lockfiles, configuration examples and demo helpers. The ZIP excludes the actual key, installed dependencies and emulator records. `Start-Demo.ps1` checks Node/Java, installs locked dependencies, prompts privately for the key, starts the local services and waits for callable readiness before seeding. Subsequent starts preserve existing fixture data; graceful shutdown exports local data for import next time.

The prerequisites check passed using Windows PowerShell, Node 26.13.1 and Java 21. The documentation requires Node 24.12+ and Java 21+. The receiving laptop does not need Flutter. Native Android/iOS builds are outside this Windows web handoff.

Both backend dependency sets installed successfully from the packaged lockfiles in a fresh directory on the C: drive. The copied backend then ran on isolated Auth/Firestore/Functions ports using a separate `demo-mindcare-portable` project. Preparation created all six synthetic accounts, a second preparation preserved a changed profile, and the student signed in and saved a mood through the packaged callable. This separately passed rehearsal case is in addition to the 598 application/backend tests. It used the packaged code and dependencies without Flutter or workspace package links. Gemini was off for this no-key package rehearsal; its live checks were performed separately as described above.

The launcher was checked for prerequisite parsing and port-conflict rejection; the full foreground `Start-Demo.ps1` was not used against the occupied default ports on the development PC. The isolated backend rehearsal therefore does not establish that every Windows installation will launch without local setup.

## GitHub checkout launcher follow-up

The source workflow now uses `scripts/demo/Start-Demo.ps1` directly from a clone, as described in the [GitHub checkout guide](../windows-source-demo.md). It detects the repository, checks Flutter/Dart as well as Node/Java, builds all three web apps and serves only their build directories. Keys/settings stay in the ignored local files, and source-demo logs/exports stay under ignored `build/demo-runtime`.

Executed follow-up checks: read-only `-CheckOnly` passed while preserving local key/settings hashes; actual `-BuildOnly` completed `flutter pub get` and all three emulator debug builds; the normal launcher rejected occupied demo ports before starting work; 21 source-mode HTTP/access checks and 15 packaged-mode regression checks passed. JavaScript syntax, PowerShell parsing and whitespace checks also passed. Tests used Flutter 3.50.1 with Dart 3.14.0. The checked-in dependency lockfile requires Flutter 3.44+ and Dart 3.13+.

Dependency-install markers now hold the Node lockfile hash, so a later pull that changes dependencies triggers installation. First-run settings enable Gemini only when a key is supplied. Existing settings are not rewritten; an enabled configuration with an empty key reports a setup error. No Dart feature or backend business logic was changed in this follow-up, and no receiving-laptop rehearsal or full foreground launch on the occupied default ports is claimed.

## Full two-app launcher and browser rehearsal

On 8 December 2026 the actual source launcher was run with `-AppCount 2`. The existing synthetic demo was exported before restarting, and its nine Auth accounts and eight profiles were imported. An ID inventory matched before browser tests. The launcher built student/counsellor, installed the locked backend dependencies and started those web apps on ports 8301 and 8302; port 8303 remained closed. Firebase used its normal separate backend ports.

The first full run exposed a slow worker start: the 45-second discovery setting also applied to the chat worker's socket readiness, and the emulator left that request hanging after the worker wait failed. The launcher now allows 300 seconds and preparation waits sequentially for signed-out 401 responses from account setup, chat, mood-save and review callables. This warms their workers without creating records. Short three-second repeated probes were replaced with a wait long enough for one worker, avoiding overlapping cold starts. The restarted launcher reached all four readiness checks before browser testing.

The following checks passed in Chrome against the running two-port source demo:

- Seeded student and counsellor sign-in, persisted-login reload and local-only Auth destinations.
- Student opening the assigned conversation, sending a confirmed message, counsellor receiving/replying and student receiving the reply.
- Actual Gemini review of a new synthetic distress message without the keyword marker, the linked original message, counsellor acknowledgement and completed review.
- Mood 3/5 saved, replaced by 5/5 on the same campus day, then confirmed in history after a reload.
- A synthetic journal entry saved and reopened after a reload.
- A new synthetic student registered, signed out and signed back in through the browser.

Stored-record assertions separately confirmed exactly three conversation messages with the expected senders, completed Gemini decisions for ordinary/no-review and distress/review, one assigned reviewed alert with its original-message ID and review note, today's replacement mood score, one journal entry, the new Auth account/profile and retention of every original account. Browser screenshots and local execution logs are kept under ignored `build/delivery-checks`; they contain only synthetic test records.

The first dependency installation was slow on this machine (Firebase CLI setup/audit took seven minutes). Its completed install marker means subsequent launches reuse the same lockfile installation. No backend business rules or Flutter feature code were changed during this rehearsal.

## Dependency audit findings

The Functions runtime installation reported zero audit findings. The separate `backend/firebase` CLI/emulator/rules-test tooling reported 20 vulnerable package records: 6 high and 14 moderate. The highest paths included the rules-test Firebase SDK's gRPC 1.9.16 and Firebase CLI's tar 7.5.24 archive handling. An `--omit=dev` audit of that tooling package returned zero because all its dependencies are development tools; this does not eliminate their exposure or establish a clean overall security audit.

These findings remain open. Forced audit fixes suggested major downgrades of Firebase tooling/SDKs and were not applied. Dependency changes need separate review under the project instructions. The two-port loopback synthetic rehearsal passed, but its success is not a production-security approval.

## Limits and rehearsal

The application is prepared for a synthetic university demonstration. A rehearsal on the receiving laptop is still required to check its installed tools, internet, browser and available ports. It is not a live student service or clinical deployment approval. Real email delivery, real device push, HTTPS hosting and production data access are not established by these emulator tests.

The live smoke check covers only six English examples. Detection in other languages, real-world missed/incorrect flags and clinical effectiveness remain unverified. Gemini is restricted to explicitly allowlisted synthetic accounts. Reviewers must make their own judgement; analysis failures request human review and do not count as negative decisions.

A fresh dependency-install rehearsal initially exhausted the development workspace's E: drive. Generated copies were preserved and the rehearsal moved to the C: drive. This is why the receiving-laptop guide requires free space and a rehearsal. The existing demo processes and their in-memory records were not stopped or reset.

Code, tests and packaging were developed with Codex assistance and require team understanding and academic disclosure. See the [Windows setup and demonstration guide](../windows-demo.md) for the exact launch steps.
