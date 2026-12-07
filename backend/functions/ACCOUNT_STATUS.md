# Enable and disable accounts

The `setAccountStatus` callable in `asia-south1` accepts `{ uid, status }` from a signed-in administrator. Status is `active` or `disabled`. The target must have a student or counsellor directory record with an email matching that Firebase Auth account.

Disabling blocks new Firebase sign-ins and revokes refresh tokens. Re-enabling requires a new sign-in. The server synchronizes the status in `accountDirectory/{uid}` and any existing `userProfiles/{uid}` and returns `{ uid, status }`. If a call fails after Auth changed, retry with the same status. The per-account lock prevents overlapping updates and expires if a worker stops unexpectedly.

View Users in the Admin Dashboard confirms account status changes before calling this function. The live dashboard uses the deployed function. Protected Firestore collections check the profile status during disablement. Revocation-aware backend checks are still required wherever an already-issued token must be rejected after re-enabling.

## Try the Dashboard locally

Start the shared Firebase emulators and load the synthetic admin and student accounts using the steps in [the Firebase setup guide](../firebase/README.md). From `apps/admin_dashboard`, run:

```powershell
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATORS=true
```

Sign in as the synthetic admin, open **View Users**, and choose **Enable** or **Disable** on a seeded account.

## Test locally

From the repository root, use Node.js 22, Java, and the Firebase CLI.

```powershell
npm.cmd --prefix backend/functions ci
firebase.cmd emulators:exec --config backend/firebase-functions.json --project demo-mindcare-status --only auth,firestore,functions "npm.cmd --prefix backend/functions run test:admin:status"
```
