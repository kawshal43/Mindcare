# Live web verification handoff

The confirmed development project is `mindcare-dev-9e7f4` (MindCare Dev). The available final test platform is a web browser on another PC. This repository's local emulators and compiled web checks do not establish real email delivery or live FCM delivery.

## Access and configuration

The Firebase CLI on the development PC was not authenticated during this work. A project maintainer must sign in locally with `firebase login` using an account that already has access to this project. Do not share login tokens, service-account keys or private keys in chat or Git.

In Firebase Console, open **Project settings → General → Your apps**. Confirm the web apps used by the student, counsellor and administrator builds. Each web app has public Firebase configuration fields. The admin's existing checked-in web registration points to the confirmed project. Student/counsellor live builds read their configuration through Dart defines.

Example public configuration for a student or counsellor web build:

```json
{
  "USE_FIREBASE_EMULATORS": "false",
  "FIREBASE_PROJECT_ID": "mindcare-dev-9e7f4",
  "FIREBASE_API_KEY": "COPY_THE_WEB_APP_PUBLIC_API_KEY",
  "FIREBASE_APP_ID": "COPY_THIS_WEB_APP_ID",
  "FIREBASE_MESSAGING_SENDER_ID": "2331278782",
  "FIREBASE_AUTH_DOMAIN": "mindcare-dev-9e7f4.firebaseapp.com",
  "FIREBASE_STORAGE_BUCKET": "COPY_THE_CONFIGURED_BUCKET_IF_USED",
  "FIREBASE_WEB_PUSH_KEY": "COPY_THE_PUBLIC_WEB_PUSH_CERTIFICATE_KEY"
}
```

Save the actual configuration outside the repository. From the relevant app directory, build with `flutter build web --dart-define-from-file=C:/path/to/the-web-config.json`. The admin build currently uses its existing `firebase_options.dart`; pass `--dart-define=USE_FIREBASE_EMULATORS=false` and the public `FIREBASE_WEB_PUSH_KEY` for that build. All three apps use emulators by default.

Authentication must enable the email/password provider. Confirm the test site's authorized domain, email verification and password-reset templates, permitted student email domains in private `registrationSettings/current.allowedEmailDomains`, and an existing administrator Auth claim. Use team-controlled test accounts, not real student records.

Web device notifications additionally need the Firebase web push certificate/public VAPID key, a supported browser, HTTPS, the built `firebase-messaging-sw.js` file, explicit user permission and a matching project/sender configuration. Private `pushSettings/current.enabled` must be enabled by the maintainer after configuration review. A saved in-app preference alone does not establish device delivery. Permission prompts can be blocked by browser or operating-system settings.

The current backend changes require deployment of the reviewed functions, Firestore rules and indexes. Deployment and publishing a test site are separate external actions; this work does not silently deploy them or change live access settings. The existing backend config does not define a three-app Hosting site. Agree the test host/site names before publishing a link for the other PC. A localhost URL on this PC cannot be opened as localhost on another PC.

## Controlled acceptance checks

| Check | Evidence to record on the agreed test site |
| --- | --- |
| Student verification | Eligible test address receives its verification link; profile access begins only after verification. |
| Password reset | Generic response; controlled inbox receives the link; the old password fails after reset and the new password succeeds. |
| Password change | Wrong current password fails safely; correct current password changes it; inputs clear. |
| Admin email change | Current address stays displayed while pending; verified new address signs in with the same UID/admin access; old address no longer signs in. |
| Device permission | Denied permission keeps the in-app inbox usable; enabling is an explicit user action. |
| Push delivery | Trigger one synthetic update; record server acceptance and actual browser receipt separately. Test foreground, background and closed-app behaviour. |
| Notification open | Account/resource item opens only the authorized admin list. Clinical updates open only the correct participant's data. Unsaved notes/forms remain protected. |
| Account switch/logout | One installation belongs to the current account and audience; delayed cleanup does not remove the new binding or show another account's data. |
| Separate PC | Use the agreed HTTPS test link and repeat sign-in, account controls and notifications in the available browser. |

Record dates, browser/OS versions and observed results without exposing action codes, passwords, device IDs or private records in screenshots. Real email and push checks remain pending until these steps are actually performed. Android and iOS builds/device checks are outside the available web-only test platform. Gemini remains deferred.
