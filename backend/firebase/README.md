# Firestore account directory

The admin dashboard reads `accountDirectory/{uid}`, using the Firebase Authentication UID as the document ID. Each document has these fields.

| Field | Type and values |
| --- | --- |
| `fullName` | String |
| `email` | String |
| `role` | String, either `student` or `counsellor` |
| `status` | String, either `active` or `disabled` |
| `createdAt` | Firestore timestamp |

The rules allow users with the `admin: true` claim to read the directory. Client writes are denied. Trusted student registration, counsellor provisioning and account-status operations maintain these records. Use the emulator seed for synthetic development accounts. Keep passwords, mood records and messages outside this directory.

From the repository root, a project maintainer can deploy the rules to the development database with this command. If the database already has rules for other features, merge the directory rule into that ruleset before deploying.

```powershell
firebase.cmd deploy --only firestore:rules --config backend/firebase/firebase.json --project mindcare-dev-9e7f4
```

Run the Admin Dashboard in emulator mode using the guide below. Open **View Users** and click **Refresh users** after provisioning or changing an account. The dashboard account counts use the same directory. Live project access and deployment require a separate reviewed setup.

## Local authentication foundation

Use the `demo-mindcare` project for local development. It has no live Firebase resources. Install Node.js and Java 21 or later, then install the packages from the repository root:

```powershell
npm.cmd --prefix backend/firebase ci
npm.cmd --prefix backend/functions ci
```

Start Authentication on port 9099, Firestore on port 8080 and Functions on port 5001:

```powershell
npm.cmd --prefix backend/firebase run emulators
```

The emulator UI is at `http://127.0.0.1:4000`. Callables and Firestore triggers run through the local Functions emulator.

In a separate PowerShell terminal, seed the synthetic accounts:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
npm.cmd --prefix backend/functions run seed:emulator
```

The seed refuses non-demo project IDs and non-local emulator addresses. It resets these fixtures on each run and does not log their private contents. The shared password below belongs only to the synthetic emulator accounts; passwords are held by Firebase Authentication, not Firestore.

| UID | Email | Access |
| --- | --- | --- |
| `student-demo` | `student@mindcare.test` | Active student |
| `counsellor-demo` | `counsellor@mindcare.test` | Active counsellor |
| `other-student-demo` | `other.student@mindcare.test` | Unrelated student |
| `other-counsellor-demo` | `other.counsellor@mindcare.test` | Unrelated counsellor |
| `disabled-student-demo` | `disabled.student@mindcare.test` | Disabled student |
| `admin-demo` | `admin@mindcare.test` | `admin: true` Auth claim |

Emulator password: `MindCareDemo123!`
## Run all three web apps locally

From the repository root, use a separate PowerShell terminal for each app. The three ports give the apps separate browser sessions. All three apps use the same `demo-mindcare` Auth and Firestore emulators and the accounts above.

```powershell
# Student terminal
cd apps/student_app
flutter run -d chrome --web-port=8301 --dart-define=USE_FIREBASE_EMULATORS=true

# Counsellor terminal
cd apps/counsellor_app
flutter run -d chrome --web-port=8302 --dart-define=USE_FIREBASE_EMULATORS=true

# Admin terminal
cd apps/admin_dashboard
flutter run -d chrome --web-port=8303 --dart-define=USE_FIREBASE_EMULATORS=true
```

The clients use callable regions that match their server exports. Account administration uses `asia-south1`, and student and counsellor support operations use `us-central1`. Both regions use the local Functions emulator on port 5001.

## Student wellbeing and support resources

- An active student saves a daily mood through the `saveDailyMood` callable. The server assigns the Sri Lanka campus date and replaces the existing record for that day. The score is 1–5 and the optional reflection supports up to 2,000 characters.
- Journal entries are private to the active student who owns them. The journal supports new entries and edits. The title limit is 120 characters and the body limit is 10,000 characters.
- Admins manage `supportResources`. New resources start as drafts unless explicitly published. Students query published records. Links are optional and use HTTPS. Dashboard resource counts come from these stored records.
- The admin activity feed reads trusted counsellor provisioning and account status changes from `accountActivity`. Each entry includes the actor ID, affected account ID, action and server time.

## Profiles and permissions

`userProfiles/{uid}` is the authoritative student/counsellor access record. Trusted provisioning sets `role` (`student` or `counsellor`) and `status` (`active` or `disabled`). The remaining fields are `displayName`, `anonymousChat`, `notificationsEnabled`, `isOnDuty`, `workingStartMinutes` and `workingEndMinutes`. Working hours are minutes after midnight, with defaults 540–1020. A start must precede its end within the same day.

Owners can get their own profile, including when disabled, but cannot list profiles or create/delete one. Active owners may change their name and boolean preferences. Active counsellors may also change duty status and valid working hours. No client can change a role or access status. The admin account uses its existing Auth claim; it has no student/counsellor profile.

`counsellorDirectory/{uid}` contains only `displayName`, `isOnDuty`, `status`, `workingStartMinutes` and `workingEndMinutes`. Active students/counsellors can read active records. Directory queries must include `where('status', '==', 'active')`. Directory writes remain trusted-server operations. A profile trigger keeps counsellor display names, status, duty and working hours in sync by reading the current authoritative profile. Older trigger deliveries cannot restore stale availability.

Admin access to `accountDirectory` remains unchanged. An admin claim does not grant access to private student/counsellor profiles or clinical records. Missing or disabled profiles cannot access protected messaging data.

## Verification

Run the rules tests with a temporary Auth/Firestore emulator session:

```powershell
npm.cmd --prefix backend/firebase test
```

If emulators are already running, use `npm.cmd --prefix backend/firebase run test:rules`. These rules tests clear the demo Firestore data; run the seed again afterwards. They cover profile privacy, role escalation, disabled access, field validation, safe-directory queries and the existing admin boundary.

Run the standalone keyword matcher and seed safety checks:

```powershell
npm.cmd --prefix backend/functions test
```

No live rules or functions are deployed by these commands. Native student/counsellor application targets and live Firebase configuration still require a separate setup handoff.

## Student registration and messaging

`completeStudentProfile` creates a student profile and administrative directory entry together. Repeated and concurrent retries reuse the same Auth UID without overwriting the existing profile. Admin, counsellor and disabled identities cannot use this operation to become students. The demo environment accepts synthetic `.test` email domains only. Live registration requires a verified Auth email and an exact domain match in the private `registrationSettings/current.allowedEmailDomains` array; it stays unavailable until the team configures eligibility.

`openConversation` lets an active student choose an active counsellor. It checks both current Auth accounts and profiles, and uses a stable SHA-256 ID for the pair. New anonymous conversations use a `Student ABC123` alias. If the student has disabled anonymous chat, a new conversation uses their profile display name. Changing that preference does not rewrite existing conversation aliases.

Conversation documents and read markers are server-owned. Only active participants can read their conversation and saved message history. New messages require both participants' profiles to be active, the authenticated sender ID, 1–4000 non-blank characters and a server timestamp. Sent messages cannot be edited or deleted by clients. Trusted account-disabling operations must update `userProfiles.status` together with the Firebase Auth disabled flag, because Firestore rules use the authoritative profile.

Inbox queries filter on the signed-in `studentId` or `counsellorId` and sort by `lastMessageAt` descending; the composite indexes are included. `onMessageCreated` updates the private inbox preview to at most 160 characters and ignores older/duplicate events using the stored timestamp and message ID. The complete text remains in the message document. `markConversationRead` advances only to a stored message timestamp, or the current inbox timestamp if no message ID is supplied; it never marks a future message read using the server clock.

To run server helper integration tests, start only Auth and Firestore so automatic Functions triggers do not race the explicitly invoked handlers:

```powershell
.\backend\firebase\node_modules\.bin\firebase.cmd emulators:start --project demo-mindcare --only auth,firestore --config backend/firebase/firebase.json
```

In a separate terminal with the three emulator environment variables shown above:

```powershell
node --test backend/functions/integration/student_profile.js
node --test backend/functions/integration/messaging.js
node --test backend/functions/integration/risk_alerts.js
node --test backend/functions/integration/push_notifications.js
node --test backend/functions/integration/sessions.js
```

These integration fixtures have separate synthetic UIDs and are removed after testing. The messaging suite checks persistent conversation reuse, aliases, active-role access, history and preview ordering, read-marker races and safe directory synchronization. It invokes the same helpers as the callable/Firestore wrappers; a full app demonstration must also run the Functions emulator.

With all three emulators running and the six demo accounts seeded, verify the actual HTTP callable and automatic trigger wiring:

```powershell
node --test backend/functions/integration/messaging_runtime.js
```

This runtime check uses only local emulator addresses and synthetic messages. It verifies a student send, counsellor reply, read marker, unrelated-account denial, sender-spoof denial and directory synchronization. It leaves the synthetic conversation available for the app demonstration.

## Prototype flags and human review

For a real pilot, the project team needs to name the reviewer and backup, agree the service hours and escalation procedure, and approve who maintains the detector configuration. The demo can show an assigned counsellor reviewing a synthetic flag. Real configuration and operating arrangements remain pending.

The emulator seed writes private `riskSettings/prototype` configuration with `enabled: true`, `keywords: ['demo review']` and `detectorVersion: 'keywords-demo-v1'`. This phrase is a synthetic test marker, not a clinical rule. There is no built-in clinical lexicon. Optional external Gemini review is disabled by default and restricted to allowlisted synthetic emulator accounts; see the [setup and test guide](../../docs/gemini-setup.md). Its separate trigger uses private `geminiProcessing` and `geminiUsage` records and the existing alert IDs. Live settings must be reviewed and configured separately; the emulator seed cannot write them.

Only student messages are checked. Matching ignores case and repeated whitespace, uses complete phrase boundaries, and does not interpret context, negation, intent or diagnosis. It can miss concerning messages and flag ordinary ones. A flag requests human review by the assigned counsellor; it does not guarantee immediate support or an emergency response. The team still owns the escalation procedure and service expectations.

`riskAlerts/{messageHash}` links the conversation, original message and assigned counsellor. It stores the existing conversation alias, the generic reason `Prototype keyword flag`, actual detector version and review state. It does not invent a severity or diagnosis. A qualifying message creates one alert even if its trigger arrives late, runs again, or the assigned counsellor becomes disabled after the message was accepted. Disabled counsellors cannot read or review alerts until reactivated.

`reviewAlert` requires the current assigned counsellor's active Auth account and profile. Review moves from `new` to `acknowledged` to `reviewed`, with server timestamps and reviewer UIDs. Notes are limited to 2000 characters. Same-state retries do not overwrite notes or timestamps; clients cannot directly write alerts.

Private `messageProcessing/{messageHash}` records hold only routing IDs, a generic status, detector version and processing time. Missing, disabled or malformed settings never supply an implicit rule or create an invented flag. Configuration errors are recorded without logging message content. The first processing decision stays fixed on retry; changing settings does not automatically rescan older messages. A separate approved reprocessing procedure would be needed for those records.

Every accepted message creates one durable `userNotifications/{recipientUid}/items/message-{messageHash}` record for the other participant. A qualifying student message also creates `alert-{messageHash}` for the assigned counsellor. Titles and bodies remain generic; source text, student identity, matched phrases and review notes are never copied into notification previews. Active recipients can read their own records and mark them read, but cannot change server-owned content or delivery status.

In-app records are independent of push permission and preferences. Their initial `pushStatus: pending` does not mean a platform notification was delivered, viewed or reviewed. The notification trigger records the separate push outcome described below.

With Auth, Firestore and Functions emulators running and the demo accounts seeded, verify ordinary and qualifying messages, automatic flag creation, generic notifications, review permissions and review persistence:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
node --test backend/functions/integration/risk_runtime.js
```

This check leaves a new synthetic flag available for the app demonstration and restores the valid demo settings after its malformed-configuration fixture.

## Device registration and push transport

The client uses the current Firebase Messaging `register()` / `onRegistered` flow and sends the resulting Firebase Installation ID (FID) to `registerDevice({installationId, platform})`. Supported platforms are `android`, `ios` and `web`. The callable checks the current active Auth account and profile and derives the UID itself. Clients cannot choose a UID or directly read/write registration records.

Private `deviceRegistrations/{sha256(installationId)}` records contain `uid`, `installationId`, `platform`, `updatedAt`, `targetType: fid` and `audience: clinical|admin`. Older registrations without an audience belong only to the clinical audience. Registering the same installation after an account switch moves its single binding to the current account and audience. `unregisterDevice({installationId})` removes only the caller's binding; an old account's delayed logout cannot delete a newer account's registration. A disabled owner can still remove their own binding using their existing authenticated session during sign-out.

`onNotificationCreated` checks the recipient's current Auth account, authoritative profile and notification preference. Live dispatch additionally requires private `pushSettings/current` with `enabled: true` after the team approves and configures the Firebase apps and FCM setup. No emulator seed enables live push. Web delivery also needs the approved app configuration, service worker and VAPID setup; Apple delivery needs the relevant push capabilities and APNs configuration.

Administrators use the separate owner inbox, preference and device permission described under [Administrative notifications](#administrative-notifications).

The server calls Firebase Admin `send({fid, notification, data})`. It always uses the generic title `MindCare update`, body `Open MindCare to view an update.` and only an opaque `notificationId` in `data`. It does not forward the durable record's title/body, source messages, student aliases, review notes or clinical type. The FID API is documented in the [Firebase Admin send guide](https://firebase.google.com/docs/cloud-messaging/send/admin-sdk).

| Push status | Meaning |
| --- | --- |
| `pending` | The durable item exists and its push attempt has not finished. |
| `accepted` | FCM accepted at least one device request; this does not establish device delivery, reading or human review. |
| `failed` | Dispatch failed or a previous attempt's outcome is unknown. The in-app item remains available. |
| `no_device` | No current usable registration was found. |
| `disabled` | The account, preference or live push configuration prevents dispatch. |
| `emulator` | The local demo intentionally skipped FCM. |

Private `pushDeliveries/{hash}` receipts atomically claim one attempt per recipient/notification. Duplicate invocations do not resend. A later invocation that finds an unfinished claim older than five minutes records `failed` / `outcome_unknown` without sending again. No background timer or automatic retry is used to guess whether an ambiguous network send succeeded.

Each attempt considers the ten most recently updated registrations. It checks the binding and profile again before dispatch and prunes encountered registrations older than 30 days. Explicit unregistered/invalid-FID responses remove only the same UID/FID/timestamp binding that failed; they cannot remove a refreshed or reassigned registration. The client should refresh registration on startup and the SDK registration callback. No raw FIDs, message contents or provider error payloads are logged.

The default emulator path never initializes or calls real FCM, even if live settings and synthetic bindings exist. Helper tests inject a fake sender to exercise acceptance/failure and race handling without contacting FCM. Actual platform notification delivery has not been verified against live Firebase credentials.

With all three local emulators running and accounts seeded, verify HTTP ownership changes, stale logout protection, disabled-owner cleanup, private records and automatic emulator/preference statuses:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
node --test backend/functions/integration/push_runtime.js
```

## Session requests and scheduling

`requestSession` accepts `conversationId`, a stable 20-character `requestId`, a UTC `requestedStart` string, an optional topic of at most 200 characters and `sessionMode` (`online`, `campus` or the legacy default `unspecified`). The student client creates the request ID once and keeps it for unchanged retries. The server combines that nonce with the authenticated student UID to create the session ID. Identical retries return the existing record and do not duplicate notifications; reusing the nonce with different details or a different requested mode is rejected. The immutable `requestedMode` keeps original retries valid after a counsellor changes the confirmed mode. An unchanged historical retry does not fail merely because its original time has passed or availability has changed.

New requests require an active student and counsellor in the parent conversation, including current Firebase Auth checks. The counsellor must be on duty. All selected starts use whole minutes and are interpreted against the Sri Lanka campus clock, UTC+05:30. Sessions last 30 minutes, start in the future within 365 days, fall on Monday–Friday, and fit completely within the counsellor's configured working hours. Default hours are 09:00–17:00, so the last default start is 16:30. Availability changes do not automatically cancel previously approved sessions.

`sessionRequests/{sessionId}` contains the conversation and participant IDs, existing student alias, `requested` status, requested start, initially null scheduled start, duration, topic and creation time. The server also keeps a revision counter and the actor/time of later changes. Active participants can read their own records and query by `studentId` or `counsellorId`, ordered by `requestedStart`. Clients cannot write these records directly.

The assigned active counsellor uses `respondToSession` to schedule or decline a request. A scheduled request may be rescheduled or cancelled. The student can cancel their own requested or scheduled session. Declined/cancelled records cannot reopen. Repeating the same status and scheduled time is harmless, does not increment the revision, and does not duplicate notifications. Active owners may still cancel when the other participant is unavailable.

Scheduling/rescheduling may also set `sessionMode` and plain `meetingDetails` (at most 500 characters). These instructions are visible to both participants and must exclude confidential notes. Older records use `unspecified` and empty instructions. A retry is unchanged only when the status, time, mode and instructions all match. Only scheduling accepts mode/instruction changes. No video-call provider is integrated.

Private `scheduleLocks/{hash}` records hold a counsellor's reservations for one campus day. Approval reads that day's reservations and rejects any overlapping 30-minute interval, including different starts such as 09:00 and 09:15. Adjacent intervals such as 09:00–09:30 and 09:30–10:00 are allowed. Rescheduling reads the old/new day locks and releases/reserves in the same transaction; a conflicting reschedule leaves the original booking intact. Cancellation releases its reservation atomically. No client can read or modify these locks.

Each real request or state change creates one generic session notification for the other participant. Topics, student aliases and appointment times are not put into previews. Push preferences and emulator safeguards apply through the existing notification trigger.

The session helper suite checks campus UTC boundaries, nonce reuse, historical retries, actor permissions, actual Auth state, simultaneous overlapping approvals, adjacent slots, atomic rescheduling/cancellation, terminal states and parent membership. With only Auth/Firestore emulators running, use the helper command listed above. With all three emulators running and the six accounts seeded, check the actual callable path:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
node --test backend/functions/integration/sessions_runtime.js
```

The runtime check leaves a future scheduled session and a new request for the synthetic student account so the team can inspect the connected calendar and request screens. It does not deploy anything or use live student data.

## Confidential session notes

`sessionNotes/{sessionId}` is read with a document get/watch, not a collection list. Only the assigned active counsellor can access it. Rules check the existing session, its parent conversation's student/counsellor binding and the current counsellor profile. Student accounts, other counsellors and admin-claim accounts cannot read notes.

Required note fields are `sessionId`, `counsellorId`, `summary` and `updatedAt`; optional `followUpPlan` is a separate string of at most 10000 characters, with an empty string meaning no plan recorded. A save must use the actual session/path and authenticated counsellor ID, contain 1–10000 non-blank summary characters, and set `updatedAt` with a server timestamp. Other fields, stale timestamps and changed ownership are rejected. Existing note ownership must also match before editing. The shared save method preserves a stored follow-up if an older caller omits it. The assigned counsellor can get a missing scheduled note as an empty result so the editor can create its first note.

Creation and editing are allowed only while the session is `scheduled`. An already saved note remains readable after cancellation, but cannot be edited; a cancelled session cannot receive a new note. Requested and declined sessions do not expose notes. No client can list or delete notes. No automatic retention, expiry or deletion process is implemented; the team must approve that policy separately.

After seeding and running the sessions runtime suite with all three local emulators, verify actual client writes, fresh reads, denied cross-role/list/delete access, field spoofing, non-blank validation and the cancellation boundary:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
node --test backend/functions/integration/notes_runtime.js
```

This leaves a synthetic note on the scheduled demo session and a read-only synthetic note on a cancelled session for browser verification. Note summaries are not copied into notifications or logs.

## Administrative notifications

Administrative updates use `adminNotifications/{uid}/items/{id}`. Only the owner with an admin token claim may read their inbox or change `isRead` to `true`. Clients cannot create, delete or change other notification fields. `adminPreferences/{uid}` has exactly `notificationsEnabled` and a server `updatedAt`; only that admin can get or save it. A missing preference means device notifications are off. In-app items do not depend on push opt-in. The simple inbox shows the newest 100 items. These paths do not grant access to messages, moods, journals, risk alerts or session notes.

`onAdminAccountActivityCreated` handles server-owned counsellor creation and account enable/disable events. `onAdminResourceWritten` handles resource creation, edits and deletion. Both enumerate Firebase Auth users in pages and select current, non-disabled admin claims. A second Auth check excludes accounts whose claim/status changed after listing. They copy only generic text, event type and the opaque account/resource target ID into each inbox. Account items use the activity ID; resource items use the stable CloudEvent ID, so retries preserve existing read/push status and later edits remain distinct. Partial fanout failures remain retryable. There is no automatic history backfill; retries still in flight enumerate currently eligible admins.

`registerAdminDevice` runs in `us-central1`, derives the UID from authentication, and checks the current Firebase Auth admin claim, enabled status and authentication time. It uses the existing hashed FID registration map with `audience: admin`; clinical registration uses `audience: clinical`. Rebinding an installation moves its single owner/audience. Legacy registrations with no audience are clinical only. Client access to registration records stays denied, and `unregisterDevice` still removes only the authenticated owner's binding, including sign-out cleanup.

The admin notification trigger reuses the generic FCM payload and delivery claims with a separate admin receipt identity. It checks actual admin access and preferences before dispatch and checks the audience, owner, preference and actual Auth account again for each device. It never puts administrative targets or source contents in push data. Private `pushSettings/current.enabled` is still required for live dispatch, and emulators never call FCM. An accepted push is separate from reading an item. The existing ambiguous-send, expiry and invalid-registration safeguards apply to both audiences.

Firestore rules evaluate the admin claim in the presented token; they cannot inspect current Firebase Auth disabled status directly. Trusted callables and push dispatch check current Auth status. Direct Firestore admin access follows the presented token until refresh/expiry; revoking refresh tokens alone does not immediately invalidate an issued ID token in these rules. Removing admin access requires session revocation and refreshed sign-in state. No admin clinical profile is created for this feature.

Run the admin and clinical transport helpers sequentially with only the local Auth/Firestore emulators, then run rules (which clear Firestore fixtures):

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
node --test --test-concurrency=1 backend/functions/integration/admin_notifications.js backend/functions/integration/push_notifications.js
npm.cmd --prefix backend/firebase run test:rules
```

After restarting all three emulators with the new functions and reseeding, check actual HTTP registration, Firestore inbox ownership and automatic account/resource triggers:

```powershell
node --test backend/functions/integration/admin_notifications_runtime.js
```

The local runtime test uses synthetic fixtures and emulator push status. It does not establish real email or FCM delivery.

## Failed-event retries and delivery limits

The Firestore triggers `onMessageCreated`, `syncCounsellorDirectory`, `onNotificationCreated`, `onAdminNotificationCreated`, `onAdminAccountActivityCreated` and `onAdminResourceWritten` explicitly enable `retry: true`. The installed Firebase Functions SDK otherwise declares failed-event retries as disabled. The metadata test checks the actual SDK-generated deployment endpoints, rather than only searching the source for an option. After an approved deployment, eligible failed asynchronous executions can be redelivered; no live deployment is performed by the local tests. See the [Firebase retry guidance](https://firebase.google.com/docs/functions/retries).

Message processing uses stable IDs and a transaction to prevent duplicate alerts/notifications. Directory synchronization reads the latest profile so an older event cannot restore stale values. Push delivery claims one receipt before attempting an external send. A transient error before that receipt is established can be retried, while an existing claim prevents repeated sends with an ambiguous outcome. An in-app item remains available even when push delivery fails.

Handled permanent outcomes, including malformed detector configuration, are recorded and returned normally; enabling retries does not automatically repair settings or rescan old messages. Likewise, no automatic push replay overrides a receipt or guesses whether a previous network send succeeded. The existing five-minute stale-claim check runs only if another invocation occurs; it is not a background recovery timer.

Helper tests manually invoke duplicate handlers and verify the stable outcomes. Emulator HTTP tests verify normal callable/trigger wiring, but do not establish production Eventarc retry timing, exactly-once external delivery or immediate human support. Any later operational replay procedure needs to preserve original event/message identities and respect stored processing/delivery decisions.

## Clinical session revocation

Clinical callables compare the authenticated token's `auth_time` with the current Firebase Auth `tokensValidAfterTime`. Profile completion makes the same check before creating a missing profile. Device unregistration checks the actual Auth session without requiring a role or active profile, so an unrevoked disabled owner can still clean up; a revoked token cannot delete a newly registered device. After re-enabling an account, sign out and sign in again, or reauthenticate. Reloading its profile does not establish a fresh session; the old session may see its active status while protected data remains denied.

Student registration and counsellor provisioning/recovery initialize a server-owned `userProfiles/{uid}.authValidAfterSeconds` value from Auth. Re-enabling an account writes the greater of its existing cutoff and the current Auth cutoff in the same Firestore transaction as the active status. Rules compare clinical sessions with this cutoff. Clients cannot add, lower, raise or remove it. Malformed stored values fail closed. Disabled or stale owners may still get their own profile status, but cannot use clinical collections with an old session. Admin claims remain excluded from clinical data.

An absent field remains compatible with older profiles by using zero. No automatic migration or live backfill runs. Before relying on rules-based revocation for existing live accounts, the project owner must deliberately synchronize their cutoffs from actual Auth records. Password changes or revocations made outside the trusted status workflow also need that metadata synchronized for direct Firestore access; callable checks always use current Auth. Cutoffs use Auth's second precision and do not cancel work already accepted before revocation. See the [Firebase session guidance](https://firebase.google.com/docs/auth/admin/manage-sessions#detect_id_token_revocation).

With an isolated full emulator suite, test actual old/fresh-token HTTP and Firestore access, monotonic status retries, device cleanup and password reauthentication using owned synthetic accounts:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
$env:FUNCTIONS_EMULATOR_HOST = '127.0.0.1:5001'
node --test backend/functions/integration/auth_session_runtime.js
```
