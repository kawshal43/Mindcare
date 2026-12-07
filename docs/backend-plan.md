# MindCare backend task plan

MindCare is Group 09’s university mental health support project. The student app records moods and connects students to support. The counsellor app handles conversations and reviews risk alerts. The admin dashboard manages accounts and publishes support resources.

This checklist comes from the *Final Project Report – Group 09*, pp. 4–19, and the Flutter repository. The setup branch starts from `origin/main` at `9146031`. That baseline has prototype flows for all three roles, including student counselling resources, a journal screen linked from the dashboard, a breathing exercise, a password-reset preview, and in-memory admin resource management. The existing backend folders and shared packages are ready for implementation. Live Firebase integration still needs to be built.

## Ownership and working agreements

| Owner | Suggested branch | Main responsibility |
| --- | --- | --- |
| **Backend lead** | `backend/accounts` | Firebase setup, authentication, profiles, account administration, and integration |
| **Member 2** | `backend/moods-resources` | Mood and journal storage, published support resources, and student support screens |
| **Member 3** | `backend/messaging-alerts` | Conversations, notifications, counsellor risk review, and session workflows |

**Core** items come from the objectives, use cases, and test cases. **Prototype** items appear in the designs or existing UI and need a scope decision before extra implementation. **Submission** items close gaps in the report and demonstration. Each task has one owner. Replace the role labels with names or GitHub handles during the team review.

- [ ] **Backend lead** — Confirm the baseline with the team and include [AGENTS.md](../AGENTS.md) in the shared branch. Review the SRS, Figma references, and course rubric with the team before confirming prototype scope. Record task owners and issue links in the setup PR. After merge, each member branches from the updated `main`.
- [ ] **Backend lead** — Agree with both owners on user IDs, role permissions, conversation and message IDs, and resource publication status. Agree on changes to shared interfaces, dependencies, and architecture before implementing them. Use `backend/firebase/` for Firebase configuration and rules, `backend/functions/src/` for server-side operations, and the existing `mindcare_core` and `mindcare_data` packages for shared models and data access.
- [ ] **Backend lead** — Agree what student information each role can see, when an identity can be disclosed for follow-up, and how long to keep messages, mood records, alerts, and notes. Use synthetic development records, keep privileged credentials out of Git, and keep sensitive content out of logs. Get team approval for the privacy design before considering any external AI service for real student messages.

## Backend lead — Firebase, accounts, and integration

- [ ] **A1.** **Core.** Set up a shared Firebase development project or emulator. Document how each app connects, which test accounts to use, and how to seed synthetic data safely. Add only the dependency and configuration changes the team approves.
- [ ] **A2.** **Core.** Connect student registration to Firebase Authentication and create the student profile. Confirm the university eligibility rule with the team. Validate inputs, handle duplicate or invalid accounts, and make retries safe if registration partly succeeds.
- [ ] **A3.** **Core.** Connect sign-in and session restoration across the student, counsellor, and admin apps. Load the correct dashboard for the account role. Show clear feedback for invalid credentials and disabled access. Connect sign-out in all three apps, including the missing student action.
- [ ] **A4.** **Core.** Implement password reset and password change using Firebase Authentication. Reuse the student reset screen and connect the reset request to Firebase.
- [ ] **A5.** **Core.** Connect personal and security settings to the signed-in profile. Coordinate with Member 3 so the chat privacy preference and notification settings have the same meaning in the profile and messaging flows.
- [ ] **A6.** **Core.** Connect the admin user list, search, filters, and dashboard counts to authorised data. Create counsellor accounts through a privileged operation. Make enable and disable actions enforce real access. Connect account activity to actual changes and record who made them.
- [ ] **A7.** **Core.** Own the final Firestore rules and indexes. Review each owner’s proposed access rules. Check for role escalation and cross-account access. Verify that password data stays in Firebase Authentication and that disabled accounts lose access to protected data.
- [ ] **A8.** **Prototype.** Confirm the purpose of the admin System Settings placeholder with the team. Implement any setting the agreed scope requires or record the deferral.
- [ ] **A9.** **Submission.** Correct the report’s project status and technology claims. Update the use case, class and activity diagrams, ERD, and architecture against the submitted build. Resolve counsellor self-registration versus admin provisioning, remove the password attribute from the application ERD, and show roles, conversation ownership, alert delivery, and the admin application boundary.
- [ ] **A10.** **Submission.** Confirm the official submission roster and contribution history before updating the cover. Update page 2 to name the final report and obtain supervisor name, signature, and date. Reconcile the Jira board, GitHub evidence, completed retrospective, and the duplicate links for CMMI minutes 02–04.
- [ ] **A11.** **Submission.** Write the project setup and run guide, identify the submitted commit or build, and prepare the student, counsellor, and admin demo accounts. Coordinate the combined test run and demonstration. Record deployment or build access if required by the course.

**First handoff.** Provide test accounts, role permissions, and a development Firebase setup. Members 2 and 3 can start with synthetic data while this is being prepared.

## Member 2 — Moods, journal, and resources

- [ ] **B1.** **Core.** Connect the 1–5 mood picker and optional reflection to storage for the signed-in student. Document the daily-entry rule and which day applies around midnight. Keep the existing same-day replacement behaviour if the team confirms it.
- [ ] **B2.** **Core.** Load saved mood history and chart data across app restarts. Handle empty history, loading, failed saves, and failed loads. Confirm that one student cannot read or change another student’s records.
- [ ] **B3.** **Prototype.** Persist entries from the existing student journal screen and load them through both the dashboard shortcut and mood-history screen. Keep journal and reflection data private to the student according to the agreed permissions.
- [ ] **B4.** **Core.** Connect the admin resource screens to persistent data. Support adding, editing, publishing, and deleting resources. Connect the dashboard resource counts to actual records. Check that only authorised admins can change resources.
- [ ] **B5.** **Core.** Show published support resources and approved emergency contact information in the student app. Reuse the counselling resources screen on `origin/main`. Confirm sources, contact details, and who keeps them current before publication. Check that contact links work and that students have a clear fallback if a link cannot open.
- [ ] **B6.** **Prototype.** Check the dedicated emergency-support design and the student dashboard search, filters, recommendations, and breathing exercise against the agreed scope. Reuse the existing breathing screen. Complete the remaining navigation and interactions the team includes.
- [ ] **B7.** **Submission.** Record actual results for TC04, TC05, and TC08 and for an admin resource change appearing in the student app. Check the mood bounds, persistence, privacy, and published-only resource access.
- [ ] **B8.** **Submission.** Source the student-support background claims and comparison of existing systems on pp. 4–6. Add references for the sources used. Capture student mood, history, and resource screens from the submitted build.

**First handoff.** Save a mood entry, reopen the student app, and show the same entry under the same signed-in account. Next, demonstrate an admin publishing a resource and a student being able to view it.

## Member 3 — Messaging, alerts, and counsellor workflows

Local prototype implementation and verification are complete on `kawshal/backend`; see [actual results and evidence](reports/member3-verification.md). Checked items refer to the synthetic emulator implementation and report handoff. Live device delivery, clinical retention/escalation policy and transferring the verified material into the academic PDF remain team handoffs.

- [x] **C1.** **Core.** Create the shared conversation records and connect the student counsellor picker and counsellor inbox. Use the agreed counsellor assignment and participant access rules.
- [x] **C2.** **Core.** Connect real-time two-way messaging and saved history. Replace the local-only send and reply paths. Handle sending, failed sends, reconnecting, and unread state. Verify that a different account cannot read the conversation or reply in it.
- [x] **C3.** **Core.** Apply the agreed anonymous display and identity access rules to chat and alerts. Coordinate with the lead on profile preferences so the interface accurately describes what the counsellor can see.
- [x] **C4.** **Core.** Decide with the lead how to handle the report’s keyword-versus-Gemini discrepancy. Document the agreed method, who is responsible for human review and escalation, and what happens when no counsellor is available. Describe service hours and response expectations accurately in the app. Use synthetic messages for testing.
- [x] **C5.** **Core.** Create a risk alert from a qualifying test message, link it to that message and its assigned counsellor, and prevent duplicate alerts on retry. Connect the counsellor’s alert list, detail view, acknowledgement, and review status.
- [x] **C6.** **Core.** Deliver alert notifications to the assigned counsellor. Connect message and student notifications where the agreed scope calls for them, including the dashboard notification entry point and preferences. Keep private message content out of notification previews. Handle failed delivery with a visible status or an in-app record.
- [x] **C7.** **Prototype.** Connect student session requests, counsellor acceptance or scheduling, calendar updates, and availability when included in the agreed scope. Replace sample-only calendars and duty status with shared data.
- [x] **C8.** **Prototype.** Connect confidential session-note storage and retrieval when included in scope. Restrict access to the authorised counsellor and apply the agreed retention rules.
- [x] **C9.** **Submission.** Record actual results for TC06, TC07, and TC11. Verify history after reopening, unauthorised access, an ordinary test message that creates no alert, a qualifying message that creates one alert, and delivery and review by the assigned counsellor. Record known missed or incorrect signals and offline handling.
- [x] **C10.** **Submission.** Capture the chat, alert, and review flows from the submitted build. Document the actual detection method, limitations, and human follow-up. Clarify which AI tools were used during development and which, if any, run inside the app. Correct the AI tool name in the report.

**First handoff.** Demonstrate one student sending a message and one assigned counsellor replying. Add the alert workflow as a second milestone. Defer decisions on session scheduling and notes to the team’s prototype scope review.

## Test ownership and submission checklist

| Owner | Report cases to run against the submitted build |
| --- | --- |
| **Backend lead** | TC01 student registration, TC02 login and role routing, TC03 invalid login, TC09 view users, TC10 create counsellor, TC12 logout |
| **Member 2** | TC04 record mood, TC05 view mood history, TC08 view support resources |
| **Member 3** | TC06 send message, TC07 counsellor reply, TC11 risk alert |

- [ ] **Each owner** — In the feature PR, record the test steps, date, build or commit, environment, expected outcome, actual outcome, and evidence with synthetic data. Label tests as passed, failed, blocked, or pending based on what ran. Identify any workflow demonstrated with mock data. Verify connected screens with loading, error, and empty states where relevant. Run relevant formatting, analysis, and tests after implementation and record actual results.
- [ ] **Backend lead** — Run a combined demo covering student sign-in, mood save and reload, student message, counsellor reply, alert receipt and review, admin account management, and resource publishing. Confirm cross-role permissions and check what happens on a failed connection or retry. Collect the results from all three owners for page 14.
- [ ] **Backend lead** — Add admin screenshots alongside the student and counsellor images. Label each image as a design or a capture from the submitted build. Include the demo steps and a recording or build reference where appropriate. Update the conclusion and limitations to match the release, check appendix access and page references, and correct unfinished text, captions, and spelling before supervisor review.
