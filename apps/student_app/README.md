# MindCare student app

Start and seed the synthetic Firebase emulators using the [workspace guide](../../README.md), then run from this directory:

```powershell
flutter run -d chrome --web-port 5000
```

The seeded student is `student@mindcare.test`, password `MindCareDemo123!`. The app uses `demo-mindcare` emulators by default. It restores the signed-in account, checks the student profile and loads only that account's conversations and sessions. Live registration requires verified email and team-configured eligibility.

Run `flutter test`, `flutter analyze` and `flutter build web` from this directory. See the [verification record](../../docs/reports/member3-verification.md) for actual checks and limitations.

Messaging, notifications and session requests use Firebase. Mood, journal and resource backend work belongs to Member 2; the existing local prototype screens should not be presented as persistent features.
