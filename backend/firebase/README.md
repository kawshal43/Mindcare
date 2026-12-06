# Firestore account directory

The admin dashboard reads `accountDirectory/{uid}`, using the Firebase Authentication UID as the document ID. Each document has these fields.

| Field | Type and values |
| --- | --- |
| `fullName` | String |
| `email` | String |
| `role` | String, either `student` or `counsellor` |
| `status` | String, either `active` or `disabled` |
| `createdAt` | Firestore timestamp |

The rules allow users with the `admin: true` claim to read the directory. Client writes are denied. Create synthetic records in the Firebase Console for development. The trusted account service will maintain these documents once provisioning is implemented. Keep passwords, mood records, and messages outside this directory.

From the repository root, a project maintainer can deploy the rules to the development database with this command. If the database already has rules for other features, merge the directory rule into that ruleset before deploying.

```powershell
firebase.cmd deploy --only firestore:rules --config backend/firebase/firebase.json --project mindcare-dev-9e7f4
```

Run the Admin Dashboard with `flutter run -d chrome`. Log in with a development admin account, open **View Users**, and click **Refresh users** after adding a test document. The dashboard account counts use the same directory.
