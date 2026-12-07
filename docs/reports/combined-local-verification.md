# MindCare combined local verification

The local integration uses the contents of main at 0bea238 and the existing team backend changes through cae0d18. The account, wellbeing and resource changes tested here are in commit 6f3c46e.

This is the earlier integration record. Later account controls, session details, notification/settings changes and their checks are recorded in [remaining-fixes verification](remaining-fixes-verification.md).

## Confirmed checks

| Check | Result |
| --- | --- |
| Backend unit tests | 46 passed |
| Firestore emulator rules | 35 passed, including private moods and journals, draft visibility and admin-only activity |
| Daily mood callable | Passed against Auth, Firestore and Functions emulators |
| Sessions and confidential notes runtime | 2 session and 2 note checks passed in one seeded emulator run |
| Flutter student | 119 tests passed |
| Flutter counsellor | 104 tests passed |
| Flutter admin | 14 tests passed |
| Shared data analysis | No issues |
| Web builds | Student, counsellor and admin builds passed in emulator mode |

The mood callable uses the Sri Lanka campus date. A new score for the same day replaces the previous score. Journal entries remain private to their owner. The admin writes draft or published resources, and only published resources are available in the student app.

## Three-app browser check

On 7 December 2026, the three web builds ran against the local Firebase emulators with synthetic accounts.

| Check | Result |
| --- | --- |
| Admin counsellor creation | Passed. The new account appeared in View Users. |
| Counsellor sign-in | Passed. The new account reached the counsellor dashboard. |
| Student counsellor picker | Passed. The student signed in and saw the new account in Campus counsellors. |
| Resource publishing | Passed. The student browser hid the draft and showed it after the admin published it. |
| Journal | Passed. The entry remained visible after the student reloaded the app. |
| Mood history | Passed after the data-loading fix. A second check-in for the same day replaced the first score, and the new score remained visible after reload. |

## Submission dependencies

- Use the root README to run the three apps and seed synthetic accounts.
- Confirm live project access, student email eligibility, delivery platforms and the people responsible for human review. The local keyword prototype requests human review for configured phrases.
- Record real email and push behaviour only after testing on the agreed live project and platform.
- Run the report's TC01–TC12 manually against the agreed submission build. Attach the actual results and new captures to the report. The report PDF was not available in this working folder.
- The earlier session-only admin profile editor and System Settings placeholder are superseded by persistent Auth account controls and saved notification preferences. See the later verification record for their actual checks.

## Architecture for the report

```mermaid
flowchart LR
    Student[Student app] --> Auth[Firebase Authentication]
    Counsellor[Counsellor app] --> Auth
    Admin[Admin dashboard] --> Auth
    Student -->|Private journal and published resources| Rules[Firestore rules]
    Counsellor -->|Assigned sessions and notes| Rules
    Admin -->|Directory, activity and resource management| Rules
    Student -->|Daily mood and support operations| Functions[Trusted functions]
    Admin -->|Provisioning and account status| Functions
    Rules --> Records[(Firestore)]
    Functions --> Records
    Functions --> Auth
```

Firebase Auth owns credentials. The user profile controls student and counsellor access. The account directory stores administrative identity and status fields. Conversations and sessions link the student and assigned counsellor. Notes remain visible to the assigned counsellor. The report should describe the configurable keyword detector and its human review workflow.
