# Enable and disable accounts

The new `setAccountStatusCallable` export accepts `{ uid, status }` from a signed-in administrator. Status is `active` or `disabled`. The target must have a student or counsellor directory record with an email matching that Firebase Auth account.

Disabling blocks new Firebase sign-ins and revokes refresh tokens. Re-enabling requires a new sign-in. The server synchronizes the status in `accountDirectory/{uid}` and returns `{ uid, status }`. If a call fails after Auth changed, retry with the same status. The per-account lock prevents overlapping updates and expires if a worker stops unexpectedly.

Register the export in the Cloud Functions entry point and connect the dashboard button in the integration step. Protected routes and data must check current account status or use revocation-aware token verification to reject already-issued ID tokens.

## Test locally

From the repository root, use Node.js 22, Java, and the Firebase CLI.

```powershell
npm.cmd --prefix backend/functions ci
firebase.cmd emulators:exec --config backend/firebase-functions.json --project demo-mindcare-status --only auth,firestore "node --test --test-force-exit backend/functions/test/set_account_status.test.js"
```
