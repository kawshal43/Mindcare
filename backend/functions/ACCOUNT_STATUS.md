# Enable and disable accounts

The `setAccountStatus` callable in `asia-south1` accepts `{ uid, status }` from a signed-in administrator. Status is `active` or `disabled`. The target must have a student or counsellor directory record with an email matching that Firebase Auth account.

Disabling blocks new Firebase sign-ins and revokes refresh tokens. Re-enabling requires a new sign-in. The server synchronizes the status in `accountDirectory/{uid}` and any existing `userProfiles/{uid}` and returns `{ uid, status }`. If a call fails after Auth changed, retry with the same status. The per-account lock prevents overlapping updates and expires if a worker stops unexpectedly.

The dashboard button can call this function once it is deployed. Protected Firestore collections check the profile status during disablement. Revocation-aware backend checks are still required wherever an already-issued token must be rejected after re-enabling.

## Test locally

From the repository root, use Node.js 22, Java, and the Firebase CLI.

```powershell
npm.cmd --prefix backend/functions ci
firebase.cmd emulators:exec --config backend/firebase-functions.json --project demo-mindcare-status --only auth,firestore,functions "npm.cmd --prefix backend/functions run test:admin:status"
```
