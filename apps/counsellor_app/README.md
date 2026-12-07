# MindCare counsellor app

Start and seed the synthetic Firebase emulators using the [workspace guide](../../README.md), then run from this directory:

```powershell
flutter run -d chrome --web-port 5002
```

The seeded counsellor is `counsellor@mindcare.test`, password `MindCareDemo123!`. The app uses `demo-mindcare` emulators by default. It checks the active counsellor role before displaying assigned conversations, review flags, sessions or confidential notes.

Run `flutter test`, `flutter analyze` and `flutter build web` from this directory. See the [verification record](../../docs/reports/member3-verification.md) for actual checks and limitations.

Students choose an active counsellor from the safe directory. The conversation retains its original student alias. Counsellor notification reading is separate from acknowledgement and review; open the linked source before taking a review action. Working hours and session times use Sri Lanka time, UTC+05:30.
