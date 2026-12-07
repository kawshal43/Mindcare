# MindCare

OUSL EEY4189 Group 09 Flutter workspace. The combined workspace connects student, counsellor and admin workflows to Firebase. It includes messaging, prototype alerts, notifications, sessions, confidential session notes, account management, private mood records and journals, and support resource publishing.

Use synthetic data with the local emulators. The combined implementation is prepared for a local web demo.

For a demonstration from a GitHub checkout on another Windows laptop, follow the [clone-and-run guide](docs/windows-source-demo.md). One PowerShell launcher builds the three apps and starts their local backend. See the [delivery verification](docs/reports/delivery-verification.md) for actual tests and remaining platform checks.

## Workspace

| Path | Purpose |
| --- | --- |
| `apps/student_app` | Student sign-in, counselling conversations and session requests |
| `apps/counsellor_app` | Assigned inbox, alert review, scheduling, availability and notes |
| `apps/admin_dashboard` | Accounts, resource publishing, account controls and administrative updates |
| `packages/mindcare_core` | Shared models and Sri Lanka time conversion |
| `packages/mindcare_data` | Firebase authentication, data access and device registration |
| `packages/mindcare_ui` | Shared UI assets and widgets |
| `backend/firebase` | Emulator configuration, access rules and indexes |
| `backend/functions` | Trusted callables, message processing and notification transport |

## Run the local demo

Install Flutter, Node.js and Java 21 or later. The Functions deployment runtime is Node 22; the current Firebase rules-test tooling requires Node 24.12 or later locally. The checked-in lockfiles identify the package versions used.

From the repository root:

```powershell
flutter pub get
npm.cmd --prefix backend/firebase ci
npm.cmd --prefix backend/functions ci
$env:FUNCTIONS_DISCOVERY_TIMEOUT = '300'
npm.cmd --prefix backend/firebase run emulators
```

The discovery setting gives Windows cold starts more time to load Functions exports and request workers. An emulator-ready banner alone does not establish request-worker readiness. The checkout launcher also warms account setup, chat, mood-save and alert-review callables before reporting ready. Keep the emulator terminal running. In another terminal at the repository root, create the synthetic accounts:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
npm.cmd --prefix backend/functions run seed:emulator
```

Run the apps from their own directories, in separate terminals:

```powershell
cd apps/student_app
flutter run -d chrome --web-port 8301 --dart-define=USE_FIREBASE_EMULATORS=true
```

```powershell
cd apps/counsellor_app
flutter run -d chrome --web-port 8302 --dart-define=USE_FIREBASE_EMULATORS=true
```

```powershell
cd apps/admin_dashboard
flutter run -d chrome --web-port 8303 --dart-define=USE_FIREBASE_EMULATORS=true
```

Use `student@mindcare.test`, `counsellor@mindcare.test` and `admin@mindcare.test` with the synthetic password `MindCareDemo123!`. The student picks the seeded counsellor to open a conversation. The ordinary message `Hello from the demo` produces a message notification. The synthetic marker `demo review` additionally requests human review in the assigned counsellor's Risk alerts screen. Acknowledge the flag before marking the review complete.

The emulator UI is at <http://127.0.0.1:4000>. Auth uses port 9099, Firestore 8080 and Functions 5001. Restarting without an export discards local data. Seeding resets fixture account settings; rules tests clear demo Firestore data, so reseed after running them.

All three apps use emulators by default. Android emulator connections use `10.0.2.2`; web and iOS simulators use `127.0.0.1`. A physical-device demo needs separately reviewed emulator host bindings and firewall settings, plus `--dart-define=FIREBASE_EMULATOR_HOST=<computer-LAN-address>`; the current loopback bindings cannot be reached from another device. A browser on another PC needs its own local setup or an agreed HTTPS test site; it cannot reach this PC through `127.0.0.1`.

## Test and build

Run `flutter test` inside each changed app or package. Run `flutter analyze` and `dart format --output=none --set-exit-if-changed lib test` in the same directory. Build each local emulator browser app with `flutter build web --debug --dart-define=USE_FIREBASE_EMULATORS=true` inside its app directory.

Use debug builds for the emulator demo with the current FlutterFire web SDK. Its emulator reconnect logic runs in debug mode; a release build that restores a saved demo login can attempt live Auth before the later emulator connection. See the [upstream reload issue](https://github.com/firebase/flutterfire/issues/18689). After replacing an older emulator release build, clear that demo site's browser storage once and sign in again. Live deployment uses its separately configured release build and still requires the checks in the live handoff.

```powershell
npm.cmd --prefix backend/functions test
npm.cmd --prefix backend/firebase test
```

Stop the running demo before the second command: it starts its own temporary Auth/Firestore emulators on the same ports. With an Auth/Firestore-only session already running, use `npm.cmd --prefix backend/firebase run test:rules` instead. Avoid running helper/rules fixtures while a browser demo or automatic Functions triggers are using the same data.

The [backend guide](backend/firebase/README.md) explains isolated helper tests, actual HTTP/trigger tests, schema and access permissions. See the [whole-app recheck](docs/reports/whole-app-recheck.md) for the latest checks, the [safe merge verification](docs/reports/safe-merge-verification.md) for the combined branch checks and [remaining-fixes verification](docs/reports/remaining-fixes-verification.md) for the preceding implementation and browser results. The [Member 3 record](docs/reports/member3-verification.md) and [combined local record](docs/reports/combined-local-verification.md) preserve earlier checks.

### Combined demonstration

1. Sign in as the admin, create a synthetic counsellor account and check the user list and activity feed.
2. Sign in as the new counsellor on the separate origin. Update availability and check the student counsellor picker.
3. In the student app, save a mood twice on the same campus day. Reopen history and confirm the new score replaced the first entry. Create and edit a private journal entry and reopen it.
4. As admin, create a draft resource, then publish it. Check that the existing resource screen on the student app updates only after publication.
5. Send the synthetic messages above, review the flag, request an online/campus session, confirm its meeting arrangements and save separate confidential summary/follow-up fields as its assigned counsellor.
6. Disable a synthetic account as admin, verify protected access closes, then enable it and sign in again.
7. Check counsellor/admin name and password controls. Admin email changes remain pending until Firebase verification; use only synthetic emulator action codes locally.
8. Create or update a resource and open the admin notification inbox. System Settings saves that admin's device preference. The newest 100 in-app updates are shown even when device notifications are off.

Report corrections and updated diagrams are in the [report supplement](docs/reports/final-report-corrections.md). The [live web handoff](docs/reports/live-web-verification.md) describes the remaining real-email, browser-push and separate-PC checks for the confirmed development project. Optional synthetic Gemini message review is described in the [Gemini setup guide](docs/gemini-setup.md).

## Privacy and prototype boundaries

Only active participants can read their conversations. Counsellors see the conversation's stored alias; anonymous mode is a display choice, not anonymity from trusted administration. Changing that preference affects new conversations and does not rewrite previous aliases. Session topics, messages and notes must not contain real student information during this demo.

The default detector is a configurable keyword prototype. Optional Gemini analysis is disabled until configured and restricted to allowlisted synthetic students in the local demo emulators. It submits only the current message text, uses a bounded request budget and requests human review when analysis fails. Either detector can miss concerning messages or flag ordinary ones. A flag requests review by the assigned counsellor. The team must agree service hours, escalation, identity disclosure and retention, approve an external-data privacy design and review provider restrictions before real use; there is no guarantee of immediate support. No automatic deletion policy for clinical records has been invented. The push transport separately prunes encountered expired device registrations.

In-app notifications remain available when device notifications are disabled or unavailable. Previews contain generic text. FCM acceptance is separate from device delivery, reading and human review. The emulator never sends real push notifications. Live Firebase app registration, eligible email domains, verified student emails, push settings, web VAPID, and Apple APNs/capabilities need a separate team setup and verification.

Code and tests were developed with OpenAI Codex assistance and should be reviewed and understood by the team in accordance with university policy. Codex does not run inside the MindCare application.
