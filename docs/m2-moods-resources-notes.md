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
