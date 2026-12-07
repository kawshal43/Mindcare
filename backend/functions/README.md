# Add Counsellor backend

The optional Gemini message-review trigger, synthetic-only configuration, retries and tests are documented in the [Gemini setup guide](../../docs/gemini-setup.md). It is disabled by default and uses no additional dependencies.

`createCounsellor` is a Firebase callable function in Mumbai (`asia-south1`). Send `fullName`, `email`, and an initial `password` from a signed-in admin session. The function verifies the admin claim against the current Auth user and returns `{ uid, created }`. The Add Counsellor form calls it and refreshes the admin account list after success.

The function creates a Firebase Auth user and writes the corresponding `userProfiles/{uid}` and `accountDirectory/{uid}` records in one Firestore transaction. The existing profile trigger updates the student counsellor picker. It sends the initial password only to Firebase Authentication. A repeat with the same email returns the existing counsellor UID and preserves the account's password, status and profile preferences. If Auth succeeded before the Firestore write, retry with the same details to complete setup. Retrying an older directory-only account also fills in its missing profile.

## Test locally

Use Node.js 22 and the Firebase CLI. From the repository root, run these commands to test with synthetic users in the local emulators.

```powershell
npm.cmd --prefix backend/functions ci
firebase.cmd emulators:exec --config backend/firebase/firebase.json --project demo-mindcare-counsellor --only auth,firestore,functions "npm.cmd --prefix backend/functions run test:admin:provisioning"
```
