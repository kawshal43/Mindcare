# M2 viva notes

## Daily moods

The student picks a mood and can add a reflection. The Flutter picker uses
indexes 0–4. `MoodScore` maps those indexes to the scores saved by the
`saveDailyMood` callable.

| Score | Picker label |
| --- | --- |
| 1 | Very low |
| 2 | Low |
| 3 | Okay |
| 4 | Good |
| 5 | Great |

The callable takes the student ID from Firebase Authentication, checks the
active student profile, and validates the integer score and optional reflection
of up to 2,000 characters. It saves the record at
`userProfiles/{uid}/dailyMoods/{YYYY-MM-DD}`. The student app watches that
collection for mood history and charts the saved scores for the campus week.

The server uses Sri Lanka time (UTC+05:30) to choose the day. For example,
18:29 UTC on 7 December is 23:59 on 7 December in Sri Lanka. One minute
later it is 8 December on campus. Saving again on the same campus date
replaces that day's score and reflection. The next campus date gets its
own document. The history screen uses the same time offset for its day and
week labels.

## Journals

The editor saves entries at `userProfiles/{uid}/journals/{entryId}`. A student
can start with a title or a note. A missing title becomes “Untitled thought”.
The limits are 120 characters for the title and 10,000 for the note. The
data adapter preserves the original creation time and sets a server update
time on each edit. A journal's optional mood uses a picker index (0–4) or
`-1` for no linked check-in. Mood history can display daily reflections
alongside journal notes. The reflections stay in their daily mood documents.

## Support resources

The admin dashboard creates, edits, publishes, and deletes documents at
`supportResources/{resourceId}`. The shared Dart model maps title,
description, category, optional HTTPS link, and publication status to
document fields. The data adapter adds the server update time. New items
start as drafts unless the admin selects Published. The student app watches
only documents with `published == true`, so publication and unpublication
change what appears in the student resource list.

## Privacy boundaries

- Firestore allows only the active student owner to read daily moods or
  read and write journal entries through the app. Daily mood writes go
  through the authenticated callable.
- Other student accounts, counsellors, and dashboard admins have no
  Firestore client access to those private records. Privileged Firebase
  service access is outside the app's role permissions.
- Admin accounts with the Firebase admin claim can manage drafts and
  published resources. Active student accounts can read published
  resources. Keep names, reflections, and other private student content
  out of resource fields and logs. Use synthetic entries for the viva.

## Viva Q&A

- **Why does the first picker option save as 1?** The picker starts at index
  0. The adapter adds one for storage and converts the saved score back to a
  picker index for the UI.
- **What happens when a student saves twice near midnight?** The callable uses
  its own clock in Sri Lanka time. Saves on the same campus date replace one
  document. At 18:30 UTC the next campus date starts. Saving with a blank
  reflection replaces any earlier reflection for that day's check-in.
- **How can a student see a reflection next to a journal note?** Mood history
  combines the two for display. The daily reflection stays with the mood
  record, and each journal note has its own document and creation time.
- **What keeps drafts out of the student feed?** The student query asks for
  published resources, and Firestore rules enforce which records each role
  can access. The Dart unit tests use a fake query to check the app's filter.
  The Firestore emulator rules tests cover access control.

## Report test-case mapping

Case names and ownership follow the [backend plan](backend-plan.md#test-ownership-and-submission-checklist).
Use the checks below as viva evidence prompts for the selected build.

| Case | Report workflow | Relevance to M2 |
| --- | --- | --- |
| TC01 | Student registration | Account prerequisite. An active student profile is needed for M2 access. |
| TC02 | Login and role routing | Start TC04, TC05, and TC08 as a student. Use the admin dashboard to prepare the TC08 fixture. |
| TC03 | Invalid login | Account access check. Failed sign-in keeps protected M2 screens behind authentication. |
| TC04 | Record mood | Save scores 1 and 5 on the same campus day. Leave the second reflection blank and confirm history shows the replacement. |
| TC05 | View mood history | Reopen history and check that the saved score appears on the correct campus date. Check the first-run empty state with a fresh student account. |
| TC06 | Send message | Member 3 messaging case. |
| TC07 | Counsellor reply | Member 3 messaging case. |
| TC08 | View support resources | Create a draft as admin. Check that it is absent for a student. Publish it, check that it appears, then switch it back to draft and check again. |
| TC09 | View users | Backend lead's admin directory case. |
| TC10 | Create counsellor | Backend lead's account provisioning case. |
| TC11 | Risk alert | Member 3 message review case. |
| TC12 | Logout | Sign out after opening a private M2 screen and check that its content is no longer visible. |

For the journal check, create and edit a synthetic note, reopen it under the
owner's account, and check that another student sees only their own entries.
