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

## Local authentication foundation

Use the `demo-mindcare` project for local development. It has no live Firebase resources. Install Node.js and Java 21 or later, then install the packages from the repository root:

```powershell
npm.cmd --prefix backend/firebase ci
npm.cmd --prefix backend/functions ci
```

Start Authentication on port 9099 and Firestore on port 8080:

```powershell
npm.cmd --prefix backend/firebase run emulators
```

The emulator UI is at `http://127.0.0.1:4000`. Functions port 5001 is reserved in the configuration; the functions entry point is added with the messaging implementation.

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

## Profiles and permissions

`userProfiles/{uid}` is the authoritative student/counsellor access record. Trusted provisioning sets `role` (`student` or `counsellor`) and `status` (`active` or `disabled`). The remaining fields are `displayName`, `anonymousChat`, `notificationsEnabled`, `isOnDuty`, `workingStartMinutes` and `workingEndMinutes`. Working hours are minutes after midnight, with defaults 540–1020. A start must precede its end within the same day.

Owners can get their own profile, including when disabled, but cannot list profiles or create/delete one. Active owners may change their name and boolean preferences. Active counsellors may also change duty status and valid working hours. No client can change a role or access status. The admin account uses its existing Auth claim; it has no student/counsellor profile.

`counsellorDirectory/{uid}` contains only `displayName`, `isOnDuty`, `status`, `workingStartMinutes` and `workingEndMinutes`. Active students/counsellors can read active records. Directory queries must include `where('status', '==', 'active')`. Directory writes remain trusted-server operations. A later profile trigger will keep counsellor display names, duty and working hours in sync.

Admin access to `accountDirectory` remains unchanged. An admin claim does not grant access to private student/counsellor profiles. Missing or disabled profiles must not grant access to protected messaging data when that feature is added.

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
