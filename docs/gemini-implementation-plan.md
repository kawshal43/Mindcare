# Gemini message review implementation

Branch: `kawshal/AiImpl`, starting from `kawshal/backend` at `a747e0a`.

Gemini will suggest synthetic student messages for the assigned counsellor's human review. The existing chat, alert IDs, notifications and `new -> acknowledged -> reviewed` workflow stay in use. No chatbot, diagnosis or automatic clinical decision is included.

## Commit and push steps

1. Record this plan and ignore local secret files.
2. Add a small Gemini REST client with strict response validation, a timeout and mocked HTTP tests. Use Node's built-in `fetch`; add no dependencies.
3. Add a separate message-analysis trigger and private processing records. Reserve work before the external call, bound retries and daily requests, and deduplicate alerts. Test against an isolated Firestore emulator. Ordinary message delivery must work independently of Gemini.
4. Update counsellor wording, document local configuration and verification, and run the relevant backend, rules and Flutter checks. Record actual results and remaining live checks.

Implementation and local automated checks are complete. See the [setup guide](gemini-setup.md) and [verification record](reports/gemini-verification.md). A real-key smoke test and model evaluation remain pending.

Each step is committed and pushed to `origin/kawshal/AiImpl` after its checks. Do not deploy Firebase or merge branches as part of this task.

## Privacy and configuration

Gemini is off by default. The first version permits only loopback Firebase emulators, a `demo-` project and explicitly allowlisted synthetic student IDs. Send only the current message text, without account IDs, names, journals, moods, session notes or conversation history. Do not log message text, API responses or keys.

Use `GEMINI_API_KEY` in the ignored `backend/functions/.secret.local` file for local testing. Production secret binding uses Firebase Secret Manager, but this version must refuse external analysis outside the synthetic emulator environment. Real student use requires a separately approved privacy design and a review of provider terms, including restrictions on sensitive data, medical advice and clinical practice.

## Failure behaviour and tests

An analysis failure is not a negative result. Exhausted retries, blocked/malformed responses and request limits create a generic human-review request. In-app notifications contain no message preview. Existing alerts and human review notes must never be overwritten on retry.

Automated tests use mocked Gemini responses and synthetic emulator records. Check strict input/output handling, ordinary/concerning messages, duplicate/concurrent events, expired work reservations, failures, daily limits, disabled/unrelated accounts and review permissions. A real-key smoke test remains pending until a key is configured. Automated response mocks cannot establish model accuracy; document measured misses and incorrect flags separately.
