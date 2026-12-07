# Member 3 verification and report handoff

Date: 7 December 2026, Asia/Colombo. Branch: `kawshal/backend`. Environment: local `demo-mindcare` Authentication, Firestore and Functions emulators; synthetic `.test` accounts only. No live Firebase deployment or real student data was used.

Local tools: Flutter 3.50.1, Dart 3.14.0, Node.js 26.13.1 and Java 21 on Windows. The configured Functions deployment runtime remains Node 22; the runtime results below came from the local emulator environment.

This record supplements the supplied Group 09 final report. Its page 14 results are labelled sample/example results and are not evidence that these implementations passed. The entries below distinguish actual checks from remaining work.

## Implementation and permissions

| Task | Implemented behaviour |
| --- | --- |
| C1–C2 | Stable student/counsellor conversations, participant-only real-time messages, saved history, bounded read positions and retry-safe message IDs |
| C3 | Server-owned conversation alias; new anonymous conversations use `Student ABC123`; a changed preference does not rewrite existing aliases |
| C4–C5 | Configured keyword prototype, one durable flag per qualifying student message, assigned human acknowledgement and review |
| C6 | Generic private in-app records, visible push outcome, opt-in device registration, guarded notification routing and preference handling |
| C7 | Student request/cancellation, counsellor scheduling/decline/cancellation, actual calendar and availability; 30-minute campus-time sessions with atomic overlap prevention |
| C8 | Session-linked confidential notes; assigned active counsellor only, scheduled-session saves and read-only access to saved notes after cancellation |

Conversation, alert and session ownership is checked by trusted server operations and Firestore rules. UI checks also prevent an old account's asynchronous result from opening another account's private route. Admin claims do not grant clinical-message, flag or note access. Disabling a user requires the lead's trusted operation to update the authoritative profile status together with Firebase Authentication.

Selected separately pushed task commits are listed below. Authentication/build prerequisites and later fixes remain visible in the branch history; these references do not assign individual academic authorship.

| Work | Commits |
| --- | --- |
| C1–C3 server ownership, inboxes and two-way chat | `8fd3806`, `3af8ed2`, `8e0052f` |
| C4 configured matcher | `c12e06c` |
| C5 durable flags and counsellor review | `0d37dd7`, `22d7a0d` |
| C6 notification transport, shared client and student UI | `48733ad`, `ddd5f12`, `30cdc35` |
| C6 counsellor notifications and web draft-preserving opens | `8446266`, `d3fa606` |
| C7 student requests, counsellor calendar and server scheduling | `b2901db`, `e0b8b13`, `dc72893` |
| C8 confidential-note rules and counsellor editor | `d648ff4`, `abfbf32` |
| Failed-event retry declarations and deployment-metadata checks | `9f2f9d7` |
| Registration verification/recovery follow-up | `3273caa`, `b841bf2` |
| Account-switch cleanup and failed-message regression fixes | `d3f124c`, `bcd1cb7` |

## Detection and human follow-up

The emulator configuration uses the synthetic phrase `demo review`. Matching ignores case and repeated whitespace and requires whole phrase boundaries. The server stores the detector version and generic reason, not an invented clinical severity. Only student messages are classified; counsellor replies do not generate flags. Message processing receipts make the initial decision durable across trigger retries.

The assigned counsellor is responsible for opening the linked source message, acknowledging the flag and recording review/follow-up. Reading a notification does not acknowledge or review a flag. When a counsellor is off duty, saved conversations and durable updates remain available for later review; no automatic reassignment or emergency escalation is promised. New session requests require an on-duty counsellor and a valid weekday working slot. Chat explicitly warns that replies may be delayed and that it is not an emergency service.

The team still needs an approved operational escalation procedure, service coverage, identity-disclosure policy and clinical-record retention period before real use. No automatic clinical-record deletion was added. Encountered device registrations older than 30 days are separately pruned by the push transport. Local emulator data is temporary unless explicitly exported.

Known prototype limitations are deliberate and tested: a literal phrase inside a negative statement still matches; typos, other wording and messages without a configured phrase can be missed. Missing or malformed configuration does not silently invent a clinical rule. This is not a diagnosis or a guarantee of risk detection.

The matcher was also run directly on these synthetic examples on the date above:

| Input | Actual result |
| --- | --- |
| `Hello from the demo` | No match |
| `DEMO   REVIEW` | Matched `demo review` |
| `Do not use the demo review label here.` | Matched despite the negative context |
| `demo revie` | No match; a typo is missed |

## Reproducible checks

Follow the [root run guide](../../README.md) and [backend guide](../../backend/firebase/README.md). Important backend helper suites require Auth and Firestore without automatic Functions triggers; the runtime suites require all three emulators. Run fixture suites sequentially because rules tests clear the local database.

Stop the full demo first. Start this isolated test session from the repository root and keep its terminal running:

```powershell
.\backend\firebase\node_modules\.bin\firebase.cmd emulators:start --project demo-mindcare --only auth,firestore --config backend/firebase/firebase.json
```

In a second terminal at the repository root:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
npm.cmd --prefix backend/functions test
npm.cmd --prefix backend/firebase run test:rules
node --test backend/functions/integration/student_profile.js
node --test backend/functions/integration/messaging.js
node --test backend/functions/integration/risk_alerts.js
node --test backend/functions/integration/push_notifications.js
node --test backend/functions/integration/sessions.js
```

For actual callable/trigger wiring, stop that isolated session, restart the full three-emulator demo and reseed using the root guide, then use the runtime suites in the backend guide. The three environment variables above are required for both forms. Their guards reject a non-local/non-demo target.

Final recorded checks against the feature source through `d3fa606`:

| Check | Actual result |
| --- | --- |
| `flutter test` in `apps/student_app` | **119 passed** |
| `flutter test` in `apps/counsellor_app` | **104 passed** |
| `flutter test` in `packages/mindcare_data` | **29 passed** |
| `flutter test` in `packages/mindcare_core` | **11 passed** |
| Existing `apps/admin_dashboard` widget regression | **11 passed**; this does not establish live admin resource/provisioning integration |
| `npm --prefix backend/functions test` | **45 passed**, including 8 worker behaviour and 3 actual SDK retry-metadata checks |
| Firestore rules suite | **31 passed** |
| Auth/Firestore helper suites | **41 passed**: profiles 7, messaging 7, risk 7, push 12, sessions 8 |
| Actual HTTP/automatic-trigger suites | **10 passed**: messaging, risk, push, sessions and notes, 2 each |
| `flutter build web` in both apps | **Passed**; final builds took 45.0s student and 44.8s counsellor |
| Formatting and whitespace | 85 Dart files checked, 0 changes; Git diff check passed |
| Shared package analysis | Core and data: no issues |
| App analysis | Student: 26 infos; counsellor: 31 infos, all Material import deprecations. No errors or warnings. Standard `flutter analyze` exits 1 for these infos. |

The app analysis notices refer to Flutter 3.50.1 deprecating `package:flutter/material.dart`. A migration of the team's established UI imports/dependencies was not included in this feature branch.

Flutter widget tests exercise real UI behaviour through injected fake services; they do not establish a connection to Firebase. Emulator integration tests separately exercise server operations and access rules. FCM helper tests inject a fake sender, so acceptance/failure coverage does not establish actual platform delivery.

Failure handling covered by widget/service regressions includes rejected optimistic messages, preserved failed drafts, retrying the same message/request ID, delayed registration cleanup across account changes, notification permission denial, failed read markers and late results after a user changes account. A pending message is not shown as confirmed. Firestore persistence is disabled for private records; this prototype has no durable offline outbox. Keep the app open for pending writes to reconnect, and wait for confirmation before closing it. A browser refresh can discard an unsent local draft.

## Actual browser results

Chrome was run with an isolated profile, a 430 × 932 viewport and the Asia/Colombo time zone. The two web apps used separate local origins on ports 5000 and 5002. Initial feature checks used student source through `bcd1cb7`, counsellor source through `abfbf32` and backend source through `9f2f9d7`.

Final web builds and the checked-in captures use feature source `d3fa606`. The final browser pass rechecked owned notification-to-chat links, the note draft guard and alert review. Captures include both seeded synthetic fixtures and browser-created records.

| Case | Steps and expected outcome | Actual result |
| --- | --- | --- |
| TC06 | Student signs in, opens the saved counsellor conversation and sends `Browser demo hello.`; counsellor inbox receives it | **Passed.** Message confirmed as sent and displayed in the assigned inbox. Its stored message had zero matching alerts. |
| TC07 | Counsellor opens the alias-only conversation and sends `Browser demo reply.`; student receives it; reload student app and reopen history | **Passed.** Both messages remained after reload without signing in again. |
| TC11 | Student sends `Browser demo: demo review.`; assigned counsellor opens its linked source, acknowledges and completes review | **Passed.** Database inspection found exactly one alert for that message; status became `reviewed` with the synthetic review note. |
| C7 | Student requests 8 December 2026 at 09:00 Sri Lanka time; counsellor accepts; open actual calendar | **Passed.** Scheduled record stored `2026-12-08T03:30:00.000Z` and calendar displayed 09:00 on the correct campus date. |
| C8 | Enter a note, attempt to leave, choose Stay, save; reload counsellor app and reopen that session's notes | **Passed.** The unsaved text survived the guard, the confirmed note matched the database, and the same text loaded after reload. |
| Layout | Open login, chat and notes at the narrow viewport with the Firebase emulator warning visible | **Passed.** Bottom controls remained accessible above the warning. |
| C6 in-app links/preferences | Open the student/counsellor lists and owned message links; explicitly enable device updates in the demo | **Passed.** Previews stayed generic; owned chat opened; device unavailability left the in-app records usable. |
| C6 worker bridge | Inject an opaque ID from the app's actual local ServiceWorker while a session note is dirty; save the note | **Passed.** The page time origin stayed `1796614134072.4`, the exact draft remained, and the queued owned alert opened after saving. It was still `New` until separately acknowledged/reviewed. This was an injected local worker event, not actual OS/FCM delivery. |

The browser exchange used `student@mindcare.test` and `counsellor@mindcare.test`. The counsellor saw `Student 6A3FED` instead of the student's profile name. Unrelated-account, role-spoof, disabled-account and confidential-note access denials were verified in the rules and HTTP suites; these checks were not inferred from screenshots.

Screenshots are raw captures of the synthetic local build: [student chat](evidence/student-chat.png), [counsellor chat](evidence/counsellor-chat.png), [new flag](evidence/alert-new.png), [completed review](evidence/alert-reviewed.png), [session request](evidence/session-request.png), [student booking](evidence/student-session.png), [saved note](evidence/session-note.png), [draft guard](evidence/note-draft-guard.png), [student notifications](evidence/student-notifications.png), [counsellor notifications](evidence/counsellor-notifications.png) and [queued update preserving a draft](evidence/queued-notification-draft.png). They are implementation captures, not Figma designs or live-service evidence.

## Report text and remaining handoffs

Use this replacement description for the report's conflicting Gemini/keyword claims:

> The submitted development prototype checks student messages on the server against a private, configurable keyword list. It creates a deduplicated flag for the assigned counsellor's human review. The prototype does not call Gemini or another external inference service, does not diagnose a condition and cannot guarantee detection or immediate support.

OpenAI Codex assisted with source code, tests and documentation during development. It is not an inference service running inside the MindCare application. Review the final contribution wording against university policy; do not invent individual authorship, supervisor approval or test outcomes.

The supplied PDF was used as a design and requirements reference. It has not been edited. The team must transfer verified results and screenshots into the final report, reconcile the remaining diagrams/technology claims and obtain the required academic review. Member 2 moods/resources and the lead's admin provisioning/status workflow remain separate handoffs.

Live email eligibility, real device push delivery, Apple signing/APNs, Android builds and iOS builds require their respective configured environments. This Windows session has no Android SDK or macOS/Xcode, so native build success is not claimed.
