# Final report corrections and viva notes

This supplement applies to the supplied Group 09 EEY4189 report. Keep the report's original team details and academic declarations under team review. The sample results on page 14 are examples, not measured results. Use the dated verification record for actual outcomes and unresolved checks.

## Implemented behaviour

Students register and sign in through Firebase Authentication. Live student registration requires email verification and configured eligibility before a trusted function creates the student profile. Firebase Authentication owns credentials; Firestore does not contain a password attribute.

The student app stores private daily moods and journals. A second mood on the same Sri Lanka campus day replaces that day's score. Students can search published support resources and the approved counsellor directory. Home suggestions select the first two published titles alphabetically; they do not personalize results using private records or external AI.

Students and assigned counsellors exchange messages through their private conversation. The server owns the conversation alias and recipient notifications. The configurable keyword prototype can request counsellor review of a student message. The assigned counsellor acknowledges and reviews a flag. A notification read flag is separate from risk review.

An optional Gemini trigger can also request review of an allowlisted synthetic student's message in the local emulators. It is off by default. Analysis failures request human review, and both detectors share stable alert IDs. Configuration and current verification limits are in the [Gemini guide](../gemini-setup.md).

Students request or cancel sessions. The assigned counsellor schedules, reschedules, declines or cancels them. Sessions last 30 minutes, use Sri Lanka campus time and enforce weekday availability and overlapping reservations on the server. Online/campus mode and optional meeting instructions are visible to both participants. Older records show an unspecified mode. Online mode records arrangements; it does not create a video call.

Session summaries and follow-up plans are separate private fields. Only the assigned active counsellor can read the session note. Scheduled sessions permit saves; cancellation preserves existing notes as read-only. Failed saves keep drafts, and navigation or notification opens must respect unsaved note edits.

Administrators provision counsellors, manage account status and publish resources. Their profile name comes from Firebase Auth. Password changes require the current password. An email-change request uses verification before changing the sign-in address and preserves the account UID. An administrative notification inbox contains generic account/resource updates; it does not grant access to clinical records. Device notification preferences are stored separately for each administrator.

## Architecture replacement

```mermaid
flowchart LR
    Student[Student Flutter app] --> Auth[Firebase Authentication]
    Counsellor[Counsellor Flutter app] --> Auth
    Admin[Admin Flutter dashboard] --> Auth
    Student --> Rules[Firestore security rules]
    Counsellor --> Rules
    Admin --> Rules
    Student --> Functions[Trusted callable functions]
    Counsellor --> Functions
    Admin --> Functions
    Rules --> DB[(Firestore)]
    Functions --> Auth
    Functions --> DB
    DB --> Events[Message, directory and notification triggers]
    Events --> DB
    Events --> FCM[Optional generic device notification]
    Events --> Review[Assigned counsellor human review]
    Events --> Gate{Gemini enabled for synthetic emulator account?}
    Gate -->|Yes| Gemini[Gemini message analysis]
    Gemini -->|Review suggested or analysis failed| Review
```

Flutter handles forms, navigation, loading and drafts. Firestore rules enforce direct record access. Trusted functions verify current roles and account status, own administrative changes and atomically reserve session slots. Triggers create durable updates and optional generic push notifications. Device delivery requires separate live configuration and verification.

Direct Firestore admin access follows the presented token until refresh/expiry; trusted callables and push additionally check current Auth account state. Revoking refresh tokens alone does not immediately invalidate an already issued ID token in these Firestore rules. This token-lifetime boundary is separate from the authoritative clinical profile status checks.

## ERD replacement

```mermaid
erDiagram
    AUTH_USER ||--o| USER_PROFILE : authorizes
    AUTH_USER ||--o| ACCOUNT_DIRECTORY : identifies
    USER_PROFILE ||--o{ CONVERSATION : studentId
    USER_PROFILE ||--o{ CONVERSATION : counsellorId
    USER_PROFILE ||--o{ MOOD : owns
    USER_PROFILE ||--o{ JOURNAL : owns
    CONVERSATION ||--o{ MESSAGE : contains
    CONVERSATION ||--o{ SESSION_REQUEST : links
    MESSAGE ||--o| RISK_ALERT : may_flag
    SESSION_REQUEST ||--o| SESSION_NOTE : has
    USER_PROFILE ||--o{ USER_NOTIFICATION : receives
    AUTH_USER ||--o{ ADMIN_NOTIFICATION : receives
    AUTH_USER ||--o| ADMIN_PREFERENCE : owns
    AUTH_USER {
        string uid PK
        string email
        string displayName
        boolean disabled
    }
    USER_PROFILE {
        string uid PK
        string role
        string status
        boolean anonymousChat
        boolean notificationsEnabled
    }
    SUPPORT_RESOURCE {
        string resourceId PK
        string title
        boolean published
        string link
    }
    SESSION_REQUEST {
        string sessionId PK
        string conversationId FK
        string studentId FK
        string counsellorId FK
        string status
        timestamp requestedStart
        timestamp scheduledStart
        string sessionMode
        string meetingDetails
    }
    SESSION_NOTE {
        string sessionId PK
        string counsellorId FK
        string summary
        string followUpPlan
        timestamp updatedAt
    }
```

This is a logical diagram, not a complete list of Firestore fields. Conversation roles are separate student and counsellor references; they must match the corresponding profile role. Resources have no stored administrator-owner UID; admin claims authorize their management. Administrative access to an identity directory does not grant access to a student's mood, journal, message, alert or note. Service-owned reservation locks, event receipts, device registrations and delivery receipts support reliability and are private to the backend.

## Activity diagram correction

```mermaid
flowchart TD
    SignIn[Sign in with Firebase Auth] --> Role{Authorized role?}
    Role -->|Student| Student[Private wellbeing, published resources and assigned support]
    Role -->|Counsellor| Counsellor[Assigned inbox, review flags and scheduled notes]
    Role -->|Admin claim| Admin[Accounts and resource management]
    Role -->|Missing, wrong or disabled access| Denied[Show a safe error and close protected views]
    Admin --> Create[Provision a counsellor through a trusted function]
    Create --> CounsellorLogin[Counsellor signs in with the provisioned account]
    Student --> Message[Send a message to the assigned conversation]
    Message --> Prototype[Configured keyword check]
    Prototype -->|Matched| Human[Assigned counsellor acknowledges and reviews]
    Prototype -->|No match| Saved[Message and generic recipient update remain available]
    Message --> Gate{Synthetic emulator account and Gemini enabled?}
    Gate -->|Yes| Gemini[Validate Gemini analysis]
    Gemini -->|Review suggested or unavailable| Human
    Gemini -->|No review suggested| Saved
```

Replace public counsellor self-registration in the old activity diagram with administrator provisioning. Do not describe a keyword match as a diagnosis or a completed human response.

## Gemini implementation and remaining evaluation

The optional Gemini message-review integration is implemented for synthetic emulator accounts, with backend-only key handling, validated responses, bounded retries and a daily request limit. Unit and worker tests use mocked decisions; the later [delivery verification](delivery-verification.md) also records six real-key synthetic examples and an actual Firebase-triggered Gemini review. These limited checks do not establish clinical accuracy or readiness for real student use. Real student use requires an approved privacy design and provider review, including restrictions on sensitive information and clinical practice. Earlier verification reports describe their original revisions and predate this integration.

## AI assistance declaration for team review

OpenAI Codex assisted with code, tests, debugging and documentation in this repository. The team must review, understand and explain the implementation and record AI assistance according to university policy. This supplement does not assert that every team member has already reviewed every change. Any claims about separate ChatGPT or Gemini use should reflect the team's actual work.
