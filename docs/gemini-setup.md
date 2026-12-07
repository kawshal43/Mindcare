# Gemini message review

This university prototype can submit an allowlisted synthetic student's current chat message to Gemini and request human review from its assigned counsellor. It does not diagnose a condition, send automatic counselling replies or guarantee detection or an immediate response.

Gemini is disabled by default. This version refuses external analysis unless Functions, Auth and Firestore use local emulators with a `demo-` project. Real student use requires a separate approved privacy design and provider review. Google's [Gemini terms](https://aistudio.google.com/docs/terms) restrict clinical practice and medical advice, and prohibit sensitive information in unpaid services.

## Configure the local demo

Use the existing [workspace setup](../README.md) and synthetic seed accounts. No new dependencies are needed. If the files do not already exist, copy these examples from the repository root:

```powershell
Copy-Item backend/functions/.env.example backend/functions/.env.local
Copy-Item backend/functions/.secret.local.example backend/functions/.secret.local
```

Open `.secret.local` in your editor and enter the key after `GEMINI_API_KEY=`. Do not paste it into chat, put it in Flutter or commit it. Both local files are ignored by Git; the example files contain no credentials.

Edit `.env.local`:

```dotenv
GEMINI_ENABLED=true
GEMINI_MODEL=your_supported_gemini_model_id
GEMINI_SYNTHETIC_STUDENT_IDS=student-demo
GEMINI_MAX_REQUESTS_PER_DAY=50
```

Choose a model available to your key that supports [generateContent](https://aistudio.google.com/api-reference/generate-content) and [structured JSON output](https://aistudio.google.com/docs/structured-output). There is no hardcoded model to become obsolete. A bad key, unavailable model or invalid output produces a human-review fallback rather than a successful negative result.

The configured development key passed synthetic checks with `gemini-3.5-flash-lite` on 7 December 2026. Google rejected `gemini-2.5-flash-lite` for this key despite listing it, so listing a model alone does not establish that it accepts requests. Availability can change; confirm an actual call with your key. Run `npm.cmd --prefix backend/functions run gemini:smoke` for the six fixed synthetic checks. This command makes real provider requests and prints only example labels, decisions and timing. The default unit-test command does not contact Gemini.

Restart the local Functions emulator after changing configuration. `GEMINI_ENABLED=false` leaves the ordinary demo without a Gemini secret requirement. Enabling Gemini binds the key to its analysis function; [Firebase Secret Manager](https://firebase.google.com/docs/functions/config-env#secret_parameters) is the deployment mechanism. No Firebase deployment is included in this implementation, and the synthetic-only runtime guard still applies if deployed.

The existing keyword demo remains available. It shares the same alert and notification IDs with Gemini, so a message has at most one review request. Its reason identifies which detector first created the flag.

## How processing works

`onMessageCreated` continues normal message delivery. The separate `onGeminiMessageCreated` trigger reserves analysis in `geminiProcessing/{messageHash}` and then calls Gemini outside the Firestore transaction. It checks active participant profiles and Firebase Auth accounts before sending any text. Only the current message text is sent, with no identity, conversation history, moods, journals or session notes. Message text may itself contain identifying information: use synthetic messages only.

The model returns a boolean and a predefined reason code. The server validates them and generates the displayed reason itself. It records the model and prompt version, without copying text, keys or raw API responses into processing records or logs.

A successful decision completes the processing record. A concerning or unclear result creates the existing assigned-counsellor alert. A blocked/invalid result or permanent failure creates a generic `Automated review unavailable. Human review required.` request. Temporary network, timeout, quota and service failures retry up to three attempts, then request human review. Chat and its notification work independently of these results.

Attempts and the global daily request budget are reserved atomically before calling Gemini. The budget defaults to 50, accepts 1 through 1000 and resets by UTC date. Retries and uncertain crashed calls count against it. Reaching it requests human review without calling Gemini. This counter is an application request limit, not a provider spending cap; configure provider billing controls separately.

Reservations last 60 seconds. Concurrent events wait or return an already finished result; claim ownership prevents an old attempt from overwriting newer work. Existing alert reasons, acknowledgements, notes, timestamps and read notifications are preserved. The same message is not automatically reanalysed after a completed or failed result, even after configuration changes.

The Functions emulator [does not automatically retry failed events](https://firebase.google.com/docs/emulator-suite/connect_functions#retrying), so the handler performs bounded retries itself. A process crash or database outage can still leave pending work. After restarting the emulators, recover a specific message from `backend/functions`:

```powershell
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FUNCTIONS_EMULATOR = 'true'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
npm.cmd run gemini:retry -- <conversationId> <messageId>
```

Replace both angle-bracket placeholders with the document IDs shown in your local emulator UI. This reads the ignored local configuration files, respects the reservation, retry and budget limits, and prints only the resulting status. It can also process an explicit synthetic message created before Gemini was enabled; there is no automatic history backfill. Do not delete processing records to reset limits.

## Test and demonstrate

See the [verification record](reports/gemini-verification.md) for executed checks and outstanding live tests.

The later [delivery verification](reports/delivery-verification.md) records the real-key smoke test, full account workflows and Windows package checks.

Backend unit tests:

```powershell
npm.cmd --prefix backend/functions test
```

Integration and Firestore access tests, using separate Auth `9199` and Firestore `8180` ports:

```powershell
npm.cmd --prefix backend/firebase run test:gemini
```

These require Java 21 or later on PATH. They use real Firebase emulators and mocked Gemini decisions; they make no Gemini API requests and do not clear the existing `demo-mindcare` demo on ports 9099/8080. They run sequentially because the rules fixtures reset their isolated database.

Counsellor checks from `apps/counsellor_app`:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test test/risk_alerts_test.dart test/widget_test.dart
```

For a real-key smoke test, enable the configuration, start and seed the ordinary demo, sign in as the synthetic student and open its counsellor chat. Send a new ordinary message, then a synthetic expression of distress without the `demo review` keyword. Check the private `geminiProcessing` result and the assigned counsellor's alert reason. A keyword flag alone does not prove Gemini succeeded. Acknowledge the flag, mark it reviewed, then confirm replaying the message does not replace the review or duplicate notifications.

Evaluate ordinary statements, distress, negation, quoted/fictional text, attempts to change model instructions and every language intended for use. Record expected and actual outcomes, missed concerns, incorrect flags and timing. Mocked decisions verify application behaviour; they cannot establish model accuracy. A key is required before reporting any real Gemini result.

## Files and responsibility

| File | Purpose |
| --- | --- |
| `backend/functions/src/gemini_analysis.js` | Small REST client, fixed prompt, JSON validation and sanitized errors |
| `backend/functions/src/gemini_message_review.js` | Synthetic-only gate, reservations, request budget, retries and alert writes |
| `backend/functions/src/index.js` | Separate trigger and scoped key binding |
| `backend/functions/scripts/retry_gemini_review.js` | Recovery of interrupted synthetic review |
| `backend/functions/test/gemini_*.test.js`, `integration/gemini_review.js` | HTTP, configuration and emulator behaviour tests |
| `backend/firebase/firebase.ai-test.json`, `test/firestore_rules.test.js` | Isolated checks and private-record access assertions |
| Counsellor risk alert screens | Explain human review and detection limitations |

No shared Dart interfaces, data models, dependencies or application architecture were changed. Code and tests were developed with Codex assistance and need team review under university policy.
