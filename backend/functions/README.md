# Add Counsellor backend

`createCounsellor` is a Firebase callable function in Mumbai (`asia-south1`). Send `fullName`, `email`, and an initial `password` from a signed-in admin session. The function verifies the admin claim against the current Auth user and returns `{ uid, created }`. The current Flutter form can be connected to this callable in a separate update.

The function creates a Firebase Auth user and writes the corresponding `accountDirectory/{uid}` record. It sends the initial password only to Firebase Authentication. A repeat with the same email returns the existing counsellor UID and preserves the account's password and status. If Auth succeeded and the directory write failed, retry with the same details.

## Test locally

Use Node.js 22 and the Firebase CLI. From the repository root, run these commands to test with synthetic users in the local emulators.

```powershell
npm.cmd --prefix backend/functions ci
firebase.cmd emulators:exec --config backend/firebase-functions.json --project demo-mindcare-counsellor --only auth,firestore,functions "npm.cmd --prefix backend/functions run test:admin:provisioning"
```
