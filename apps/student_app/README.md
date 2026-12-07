# MindCare student app

Start and seed the synthetic Firebase emulators using the [workspace guide](../../README.md), then run from this directory:

```powershell
flutter run -d chrome --web-port 8301 --dart-define=USE_FIREBASE_EMULATORS=true
```

The seeded student is `student@mindcare.test`, password `MindCareDemo123!`. The app uses `demo-mindcare` emulators by default. It restores the signed-in account, checks the student profile and loads only that account's conversations and sessions. Live registration requires verified email and team-configured eligibility.

Run `flutter test`, `flutter analyze` and `flutter build web` from this directory. See the [verification record](../../docs/reports/member3-verification.md) for actual checks and limitations.

Messaging, notifications, session requests, daily moods and journals use Firebase. A new mood check-in replaces the previous score for that Sri Lanka campus day. Journal entries remain private to their student owner and support create, edit, text search and sorting.

Resources show only admin-published records. Home search filters published resources and the counsellor directory. Suggested resources show the first two published titles alphabetically; they do not use mood records, journals or AI to personalize the list. View all opens Resources, and selecting a suggestion opens that resource search.

The null-service screens used in isolated widget previews can keep mood/journal entries only for that running session. This preview behaviour does not describe the signed-in Firebase app. See the [combined verification record](../../docs/reports/combined-local-verification.md) for the recorded local mood, journal and resource checks. Live email, device push and native platform behaviour require separate configured-environment verification.

Contact support lists the 1926 - National Mental Health Helpline, available 24/7 by [1926](tel:1926?oai_link_source=model_response_hotline) phone and [1926](sms:1926?oai_link_source=model_response_hotline) SMS, with its official [https://nimh.health.gov.lk/](https://nimh.health.gov.lk/?oai_link_source=model_response_hotline) website. The separate [OUSL Counselling Unit](https://ou.ac.lk/counselling-unit/) lists campus telephone, mobile, WhatsApp and email contacts for Monday–Friday, 08:30–16:00 Sri Lanka time. Campus support is not a 24/7 emergency service. Source details were checked on 7 December 2026; the app shows the source links and date. In immediate danger, seek a nearby trusted person and local emergency care. MindCare does not guarantee an instant response.

Contact tests mock the URL launcher and clipboard. They verify the selected link and copy fallback without making calls, sending messages or establishing real service delivery.
