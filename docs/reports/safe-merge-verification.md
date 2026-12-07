# Safe branch merge verification

Date: 7 December 2026, Asia/Colombo. The user authorized merging reviewed safe commits into `main`. Integration started from remote main `a413161` in a separate worktree; the original `kawshal/backend` checkout and the running demo were left untouched.

## Branches reviewed

| Branch tip | Commits missing from starting main | Result |
| --- | --- | --- |
| `kawshal/backend` at `6fd8641` | 12 | Integrated the already tested account, session, notification, contact and privacy fixes. |
| `kavindya/firebase_impl` at `1bd685a` | 3 | Integrated disabled resource actions during saves, failure/retry coverage and narrow-logo coverage; adapted the two tests to current admin interfaces. |
| `bhashitha/m2-moods-resources` at `c9e987c` | 16 | Integrated the reviewed validation, accessibility, data models, tests and viva notes with the compatibility resolutions below. |

The GitHub pull requests were checked as context: PR #19 had merged only the first four backend commits through `3104f91`, and PR #18 had been closed without merging. This integration was separately authorized by the user. It preserves the original commits and authors through normal merge commits; branches are not deleted.

During validation, main advanced to `dbb6aaf` through PR #20, which merged the same backend tip `6fd8641`. The candidate incorporated that concurrent merge. Its Git file-tree hash stayed identical before and after reconciliation, so the recorded app tests and builds still cover the resulting code. Publication uses a normal fast-forward push, without overwriting concurrent history.

## Compatibility resolutions

- **Mood records:** kept the current defensive parser and query. Integral numeric scores such as `2.0` still load; omitted/non-string reflections become empty strings; malformed rows do not hide valid history. The incoming strict parser would have regressed this behaviour. Added regression coverage.
- **Student search and resources:** kept `initialQuery`, filtering, retry, account/service cleanup and the Material ancestor. Added compatible resource-link tooltips and recovery guidance. The server-side `published == true` query remains intact.
- **Contacts and persistence wording:** kept the verified named contacts, shared launch/copy fallback, source date and correct Firebase-versus-preview footers. The older branch did not replace these files wholesale.
- **Admin tests:** updated reset-password and account-opening callbacks to the current APIs; reused the existing fake Firebase Auth helper. Failure tests check that actions disable during a save, errors do not claim success and retry remains available.
- **Validation:** retained the incoming journal blank-entry checks, field limits, optional reflection handling, mood-score mapping and HTTPS resource-link validation. Added focused form tests for boundaries and failed-save drafts.

No dependencies, application architecture, Firebase rules or backend JavaScript were changed beyond the already tested backend branch. Live deployment and Gemini integration remain outside this merge.

## Actual checks on the combined candidate

| Check | Result |
| --- | --- |
| Student full Flutter suite | **155 passed** |
| Counsellor full Flutter suite | **135 passed** |
| Admin full Flutter suite | **80 passed**, including three new resource-validation tests |
| Core Dart suite | **19 passed**, analyzer clean |
| Shared data Flutter suite | **40 passed**, analyzer clean |
| Student/counsellor/admin web builds | **All passed**, emulator configuration |
| App analysis | No errors/warnings; student 31, counsellor 33 and admin 23 Material import deprecation infos only |
| Formatting and source checks | Final formatting, conflict-marker, whitespace, NUL and local Markdown-link checks passed |

The new student form tests exercise blank journal rejection, title-only and untitled fallback, retained drafts and the same retry ID after failure, optional empty reflections, score boundaries and UTF-16 reflection limits. New data tests cover the preserved legacy/malformed-row behaviour. Admin resource-form coverage checks limits, HTTPS inputs and publication state.

Backend source, rules and indexes are identical to the previously verified backend branch. Its [recorded backend and browser results](remaining-fixes-verification.md) remain tied to their stated source. No rules fixtures were run against the active demo because those tests clear its data. No real email or device push delivery is claimed.

## Reproduce

From the merged workspace, run `flutter pub get`. In each app and `packages/mindcare_data`, use:

```powershell
flutter test --no-pub
flutter analyze --no-pub --no-fatal-infos
dart format --output=none --set-exit-if-changed lib test
```

In `packages/mindcare_core`, use `dart test` and `dart analyze`. In each app, build with `flutter build web --no-pub --dart-define=USE_FIREBASE_EMULATORS=true`. The analyzer infos come from the installed Flutter SDK's Material import deprecation; they were not hidden as successful zero-issue analysis.

The root README explains the synthetic local demo. The [live web handoff](live-web-verification.md) still applies to real email, push and separate-PC acceptance. Review the merged validation and privacy flow with the team before the viva; OpenAI Codex assisted with the integration review, conflict resolution and tests.
