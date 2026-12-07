# Remaining fixes: verification and report handoff

Date: 7 December 2026, Asia/Colombo. Branch: `kawshal/backend`. Final code source: **`8ed709d`**, after baseline `75ad4d1`. Checks used Windows, Flutter 3.50.1/Dart 3.14.0, Node 26.13.1, Java 21 and local synthetic `demo-mindcare` emulators. The configured Functions deployment runtime remains Node 22.

The [earlier combined record](combined-local-verification.md) and [Member 3 record](member3-verification.md) remain historical evidence for their stated source revisions. This follow-up records completed component, emulator runtime and local browser checks separately from live-project acceptance. The supplied PDF page 14 contains sample results; it is not evidence of measured passes. Use the [report corrections](final-report-corrections.md) for replacement behaviour, diagrams and AI-assistance wording.

## Changes and plain-English behaviour

| File area | Implemented logic |
| --- | --- |
| Student `features/search`, dashboard and resources | Search existing published resources and approved counsellors with simple filters. Home suggestions take two published titles alphabetically; no private-record personalization or AI. View all opens Resources. |
| Student journal and README | Explain private Firebase persistence separately from temporary null-service previews. |
| Student support contacts | Named national/campus services, distinct hours, official sources and checked date; failed external launches offer copying. Tests mock launches and never place calls. |
| Counsellor availability/account controls; admin auth dialogs | Persist actual account identity, reauthenticate password changes and guard account switches. Admin email changes require verification and retain the UID. |
| Student/counsellor sessions; shared models/data; backend sessions | Online/campus mode and participant-visible meeting details; retry identity includes request mode. Legacy records remain unspecified. Server reservations prevent overlaps. No video service or automatic meeting-link launch. |
| Counsellor notes; shared data; Firestore rules | Private summary and follow-up fields, assigned counsellor only; preserve drafts and cancellation read-only behaviour. Students/admins cannot read notes. |
| Admin notifications/settings; shared push; backend admin handlers/rules | Generic account/resource inbox updates, separate per-admin preference and device audience, stable event identities and retry-safe fanout. No clinical content in admin updates or device previews. |
| Firestore clinical access rules | Admin claims do not grant access through an accidentally retained student/counsellor profile. |

## Recorded checks

These are actual completed task runs. Flutter widget tests use injected services; emulator helper/rules tests separately check Firebase behaviour. The final combined runtime and browser checks below use compiled emulator web builds, not live Firebase.

| Check | Recorded outcome |
| --- | --- |
| Student Flutter suite | **149 passed**; after the final footer-only correction, **11 relevant existing checks passed** |
| Counsellor Flutter suite | **135 passed** |
| Core Dart suite | **12 passed**; analyzer clean |
| Shared data Flutter suite | **32 passed**; analyzer clean |
| Admin Flutter suite | **75 passed**, including 29 new notification/settings checks |
| Backend Node suite | **59 passed**, including the 7 session unit tests |
| Firestore emulator rules | **41 passed** |
| Auth/Firestore helper suites | **53 passed**: profile 7 + messaging 7 + risk 7 + clinical push 12 + sessions 9 + admin 11 |
| Auth REST emulator checks | **2 passed**, included in the runtime total below: password reset and verified email change with unchanged UID; local OOB codes, no real email delivery |
| Web builds | **Student, counsellor and admin passed**; student rebuilt after the footer correction |
| App analysis | Student **30**, counsellor **33** and admin **20** Material import deprecation infos only; no errors/warnings |
| Combined runtime | **15 passed**: messaging 2 + risk 2 + push 2 + sessions 2 + notes 2 + admin notifications 2 + Auth account 2 + daily mood 1 |
| Local Chrome UI checks | **TC01–TC12 observed successfully**, plus the feature checks and captures below |

Arithmetic check: 7 + 7 + 7 + 12 + 9 + 11 = **53 helper tests**. The 7 session unit tests already belong to Node's 59 and are not added to helpers. No grand total mixes historical, focused and final-suite runs. Standard app analysis exits nonzero for the noted infos.

## Separately pushed task commits since `75ad4d1`

| Commit | Task |
| --- | --- |
| `b7921ea` | Stop password changes after an account switch |
| `ab036be` | Counsellor profile/password controls |
| `f1f7209` | Student resource/counsellor search and filters |
| `3104f91` | Persistent admin identity/password controls |
| `3b70887` | Shared/backend meeting details and private follow-up fields |
| `4356089` | Published resource suggestions and journal wording |
| `11e326d` | Verified admin email change |
| `1c0d421` | Named support contacts and mocked launch/copy checks |
| `2cb09cd` | Counsellor meeting details/follow-up editor |
| `ec34c1c` | Student session mode and saved arrangements |
| `a92f602` | Administrative notification backend/shared foundation |
| `57d090d` | Deny clinical access to admin claims with stale profiles |

Additional separately pushed tasks: `d34f626` verifies session fields and the combined mood runtime; `6e098d4` adds the admin inbox/settings; `8ed709d` corrects mood-history persistence wording. Commit references identify reviewable changes, not individual academic authorship.

## PDF page 14: TC01–TC12 acceptance mapping

These UI observations came from the three compiled apps in local headless Chrome, operated through DevTools with synthetic accounts. Student/counsellor views used a 430px viewport; the admin dashboard used 1440px. This is separate from the user's still-pending acceptance on another PC and the live project.

| ID | Report scenario | Existing component coverage | Local Chrome UI observation |
| --- | --- | --- | --- |
| TC01 | Student registration | Auth/profile and eligibility checks | Synthetic `.test` account reached Home after registration; live verification remains separate. |
| TC02 | User login | Auth widgets and role gates | Counsellor/admin credentials opened their dashboards; new student reached Home. |
| TC03 | Invalid login | Validation/error tests | Wrong admin password showed a safe error and retained the login screen. |
| TC04 | Record mood | Campus-date callable checks | Saved Good, then Great on the same campus day. |
| TC05 | View mood history | Persistent data wiring | After rebuilding/reloading, history showed Great, 5/5 and one check-in. |
| TC06 | Send message | Messaging helper/widgets/runtime | Student message appeared in the assigned counsellor inbox and conversation. |
| TC07 | Counsellor reply | Messaging helper/widgets/runtime | Reply appeared in the student's conversation. |
| TC08 | View support resources | Published-only rules and search tests | Draft was hidden; publication appeared in Resources, Home suggestions and search. |
| TC09 | View users | Admin directory/rules/widgets | Created counsellor appeared in View Users. |
| TC10 | Add counsellor | Trusted provisioning/admin widgets | Admin form created the synthetic counsellor and confirmed setup. |
| TC11 | Risk alert | Keyword matcher and review runtime | Synthetic `demo review` message created a flag; acknowledgement and review reached Reviewed. |
| TC12 | Logout | Account-change cleanup tests | Student returned to welcome; admin returned to login and signed in with the changed password. |

## Reproduce checks

Follow the [root run guide](../../README.md), [backend guide](../../backend/firebase/README.md), [student guide](../../apps/student_app/README.md) and [live web procedure](live-web-verification.md). Use synthetic `demo-mindcare` data. Rules fixtures clear local Firestore: keep browser demonstrations and automatic triggers separate from helper/rules fixtures, and reseed afterwards.

Inside each app and `packages/mindcare_data`, run:

```powershell
flutter test --no-pub
flutter analyze --no-pub
dart format --output=none --set-exit-if-changed lib test
```

Inside the pure-Dart `packages/mindcare_core`, use `dart test`, `dart analyze` and the same formatting command.

Inside each web app directory, build with `flutter build web --no-pub --dart-define=USE_FIREBASE_EMULATORS=true`. From the root, run `npm.cmd --prefix backend/functions test`. For isolated helper/rules checks, start only Auth/Firestore in one terminal:

```powershell
.\backend\firebase\node_modules\.bin\firebase.cmd emulators:start --project demo-mindcare --only auth,firestore --config backend/firebase/firebase.json
```

In a second root terminal, run suites sequentially:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
npm.cmd --prefix backend/firebase run test:rules
node --test backend/functions/integration/student_profile.js
node --test backend/functions/integration/messaging.js
node --test backend/functions/integration/risk_alerts.js
node --test backend/functions/integration/push_notifications.js
node --test backend/functions/integration/sessions.js
node --test backend/functions/integration/admin_notifications.js
node --test backend/functions/integration/auth_account_runtime.js
```

For actual callable/automatic-trigger checks, stop the isolated session, start/seed the full three-emulator demo using the root guide, retain those variables and also set `$env:FUNCTIONS_EMULATOR_HOST = '127.0.0.1:5001'`. Run `node --test backend/functions/integration/<name>.js` sequentially for `messaging_runtime`, `risk_runtime`, `push_runtime`, `sessions_runtime`, `notes_runtime`, `admin_notifications_runtime`, `auth_account_runtime` and `daily_mood_runtime`. Sessions must precede notes. The older standalone provisioning/status suites require their own dedicated demo projects and fresh fixtures; they are not included in these 15 checks. An initial provisioning-suite attempt on the wrong emulator setup failed before provisioning and was not counted as a pass; the final compiled admin provisioning flow passed as TC10.

## Additional browser evidence

| Check | Observed outcome and capture |
| --- | --- |
| Published search | Search for Exam returned the published resource. [Capture](evidence/remaining-fixes/student-search.png) |
| Persistence wording and history | Rebuilt/reloaded app retained the single latest check-in and showed the corrected private-storage wording. [Capture](evidence/remaining-fixes/persisted-mood-history.png) |
| Campus session | Student requested Campus; counsellor accepted with room instructions; student saw Scheduled, Campus and the same instructions. [Capture](evidence/remaining-fixes/student-campus-session.png) |
| Private follow-up | Assigned counsellor saved a separate follow-up field and received confirmed success. [Capture](evidence/remaining-fixes/private-follow-up.png) |
| Human review | New synthetic flag was acknowledged and marked reviewed. [Capture](evidence/remaining-fixes/reviewed-flag.png) |
| Named contacts | Inspected service names, separate hours and sources without launching calls/messages. Launch failures/copy actions are covered by mocked tests. [Capture](evidence/remaining-fixes/support-contacts.png) |
| Account provisioning | New counsellor visible in admin directory. [Capture](evidence/remaining-fixes/admin-users.png) |
| Account controls | Admin name persisted across logout/sign-in; changed password signed in successfully and was restored to the fixture password. Counsellor name save was confirmed. |
| Pending admin email | Real emulator request kept the existing sign-in email and displayed the requested address separately. Complete action-code semantics passed in Auth REST tests; real mail delivery remains unverified. [Capture](evidence/remaining-fixes/admin-pending-email.png) |
| Preferences and inbox | Saved preference survived logout/sign-in; emulator UI stated device delivery unavailable. Generic resource item opened the current resource management list. [Settings](evidence/remaining-fixes/admin-settings.png), [inbox](evidence/remaining-fixes/admin-notifications.png) |
| Student logout | Welcome screen returned after sign-out. [Capture](evidence/remaining-fixes/student-logout.png) |

## Boundaries and submission work

The user confirmed intended project `mindcare-dev-9e7f4`; local CLI project listing failed because the CLI was not authenticated. Project access/configuration is not verified, and no live Firebase deployment was performed. The user's intended acceptance platform is web on another PC; that separate-machine test remains pending. Real email delivery, real device/OS push, Android and iOS builds have not been verified.

Direct Firestore admin access follows the presented token until refresh/expiry; trusted callables and push additionally check current Auth permissions. The inbox shows the latest 100 administrative records. Fanout has no historical backfill; retries still in flight select currently eligible admins. Neither reading an update nor push acceptance proves delivery or human review.

Gemini remains intentionally deferred. The detector is a configurable keyword prototype requesting human review, not diagnosis or guaranteed detection/support. The team must approve live eligibility, service coverage/escalation and clinical retention before real use. Transfer measured outcomes and new captures into the PDF, reconcile its diagrams/technology claims, and complete the required academic review and AI-assistance declaration. Do not replace pending results with an overall “Pass”.
