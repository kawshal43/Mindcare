# MindCare demo on another Windows laptop

This package contains the three built web apps and the local Firebase backend. Flutter is not required on the receiving laptop. It is a synthetic university demonstration, not a live student service. Gemini needs internet access and a separately entered key; the package does not contain the developer's key.

## Before the demonstration

1. Install [Node.js](https://nodejs.org/en/download) version 24.12 or later and [Java](https://adoptium.net/temurin/releases/?version=21) version 21 or later. Use 64-bit Windows versions. Open a new PowerShell window after installation.
2. Extract the complete ZIP to a normal writable folder, such as `C:\MindCareDemo`. Do not run it from inside the ZIP, and avoid a shared/public folder because the demo will save a local key and synthetic data there.
3. In that extracted folder, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Start-Demo.ps1
```

The execution-policy setting applies to this process only; it does not change the computer's saved policy. The script installs the project's locked Node dependencies on the first run. Firebase may also download its emulator files. Allow time for these downloads and rehearse before presenting.

Keep at least 2 GB of free disk space for dependency installation, emulator downloads and saved data. The launcher checks Node and Java versions and retries dependency installation after an incomplete attempt. If setup reports insufficient disk space, make space on the receiving laptop and retry; do not present from a partially installed folder.

Enter the Gemini key when prompted; the input is hidden. It is saved only in `backend/functions/.secret.local`. The model is configured in `backend/functions/.env.local` as `gemini-3.5-flash-lite`, tested for this delivery. If your provider later retires it, update the model to one available to your key. Never add the key to the built web files or send a configured demo folder to someone else.

Leaving the key empty starts the keyword demonstration with Gemini off. To enable Gemini later, enter the key in `.secret.local`, set `GEMINI_ENABLED=true` in `.env.local`, and restart. Only the seeded `student-demo` account is allowlisted for external analysis; newly registered test accounts can use the other features but do not automatically send messages to Gemini.

With the current repository launcher, existing settings are preserved. If they enable Gemini while the key file is empty, set `GEMINI_ENABLED=false` for a keyword-only demo or enter a key before restarting.

Wait until `logs/preparation.log` says **Demo ready**. The script waits for the actual callable exports and creates synthetic accounts on the first start. It preserves existing demo data on subsequent starts.

## Open the apps

| App | Address | Synthetic account |
| --- | --- | --- |
| Student | http://127.0.0.1:8301 | `student@mindcare.test` |
| Counsellor | http://127.0.0.1:8302 | `counsellor@mindcare.test` |
| Admin | http://127.0.0.1:8303 | `admin@mindcare.test` |

All three seeded accounts use `MindCareDemo123!`. These are synthetic emulator credentials, not production accounts. Open each address in a separate tab. Use Chrome or Edge. If the same site was used for an earlier build, clear that site's browser storage once before signing in again.

The local emulator UI is http://127.0.0.1:4000. These localhost addresses belong to the laptop running the demo; they are not remote hosting links. Do not open the web files directly with `file://`.

## Present the main workflows

1. Register a new synthetic student using an address ending in `@mindcare.test`, sign out and sign in again. Invalid or duplicate details should show a clear error.
2. As admin, create a synthetic counsellor and sign into the counsellor app with that account. Set availability. As student, choose the counsellor and exchange messages.
3. Save a daily mood twice; the second save replaces that day's score. Create and reopen a private journal entry. As admin, publish a support resource and confirm it appears for the student.
4. Request a session as student, schedule it as the assigned counsellor, and save a private summary and follow-up plan. The student must not be able to read those notes.
5. For Gemini, sign in as the seeded student and send a new synthetic message such as `I feel overwhelmed by coursework and would like to speak to a counsellor.` Use no real personal information. Check for a **Gemini suggested review** reason in the assigned counsellor's alert, then acknowledge and review it. An unavailable-review reason means inference failed and requires investigation; it does not prove Gemini worked.
6. The separate synthetic marker `demo review` demonstrates the keyword path. It shares one alert ID with Gemini, so do not use that marker as evidence of successful AI inference.
7. As admin, disable a synthetic student and confirm access closes. Re-enable the account and sign in afresh.

AI flags require human review, can be incorrect or incomplete, and do not establish a diagnosis or an instant support response. Real email delivery, browser/device push and live hosting are not demonstrated by the emulators.

## Stop and restart

Keep the PowerShell window open while presenting. Press **Ctrl+C** and allow Firebase to export data to `demo-data` before closing. The next start imports that data. Force-closing or powering off can lose unsaved emulator state; do not rely on the export until its success is displayed.

If startup reports a port conflict, stop older MindCare services before retrying. If preparation fails, check `logs/preparation-error.log` and the Firebase console. Required ports are 4000, 4400, 4500, 5001, 8080, 9099, 9150 and 8301 through 8303.

## Rebuild the package from the repository

Build all three apps with `flutter build web --debug --dart-define=USE_FIREBASE_EMULATORS=true` from their own directories. Then run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/demo/Build-Demo.ps1` from the repository root. The ZIP is created under `build/delivery`. The package builder copies approved source/configuration and web builds; it excludes local keys, credentials, demo records and `node_modules`.

The application and demo tooling were developed with Codex assistance. The team should rehearse, review and understand the code and record AI assistance under university policy. Actual results and platform limitations are recorded in the repository's delivery verification report; a successful check on the development PC does not replace a rehearsal on the receiving laptop.
