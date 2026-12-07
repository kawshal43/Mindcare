# Run MindCare from GitHub on another Windows laptop

Clone the project and run its source launcher. The launcher builds the three Flutter web apps, installs the locked backend dependencies, starts local Firebase emulators and creates the synthetic demo accounts. No archive or copied build files are required.

## Install once

Install Git, Node.js 24.12 or later, Java 21 or later, and Flutter. The checked-in lockfile requires Flutter 3.44 or later with Dart 3.13 or later; this workflow was checked with Flutter 3.50.1 and Dart 3.14.0. Add Git, Node, Java and Flutter's `bin` directory to PATH, then open a new PowerShell window.

Use Chrome or Edge and keep internet available for dependency downloads and Gemini. Keep several GB of free disk space for Flutter, builds and backend dependencies. Use synthetic information only.

## Clone and start

```powershell
git clone --branch kawshal/AiImpl https://github.com/kawshal43/Mindcare.git
cd Mindcare
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\demo\Start-Demo.ps1
```

The launcher performs these steps:

1. Check the installed tools, source files and available demo ports.
2. Run `flutter pub get` and build student, counsellor and admin web apps in emulator debug mode.
3. Install the backend dependencies when needed. After a pull changes a Node lockfile, its installation runs again.
4. Prompt for the Gemini key using hidden input if this laptop has no local key file. An empty key leaves Gemini off.
5. Start the web servers and Firebase emulators, then seed synthetic accounts when missing.

The first start can take several minutes. Leave the PowerShell window open. The execution-policy option applies only to this process; it does not alter the computer's saved execution policy.

To run only the student and counsellor apps on web ports 8301 and 8302, use:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\demo\Start-Demo.ps1 -AppCount 2
```

This builds and serves those two apps and leaves the admin web port off. Firebase still uses its own local backend ports. The default `-AppCount 3` starts all three apps.

Your key is stored locally in `backend/functions/.secret.local`. The launcher creates `backend/functions/.env.local` on first use, selecting the tested `gemini-3.5-flash-lite` model and enabling Gemini when a key was entered. Existing local configuration is preserved. Both files are ignored by Git, so each laptop needs its own local setup. If you previously left the key empty, add it locally, set `GEMINI_ENABLED=true` in `.env.local` and restart.

If existing settings enable Gemini while the key file is empty, startup reports that mismatch. Add the key or set `GEMINI_ENABLED=false` yourself; the launcher does not rewrite existing settings.

Only the seeded `student-demo` account is allowlisted for Gemini. New synthetic accounts can use the other features without automatically sending text to the external service. Provider/model availability may change; a failure flag means human review is needed, not that Gemini succeeded.

Wait until `build/demo-runtime/logs/preparation.log` says **Demo ready**, then open:

The launcher allows up to five minutes for a cold Functions worker on slower Windows machines. Preparation waits for the account, chat, mood-save and alert-review callables before showing ready. Backend dependency downloads can add time on the first run; subsequent starts reuse the installed lockfile versions.

| App | Local address | Synthetic account |
| --- | --- | --- |
| Student | http://127.0.0.1:8301 | `student@mindcare.test` |
| Counsellor | http://127.0.0.1:8302 | `counsellor@mindcare.test` |
| Admin | http://127.0.0.1:8303 | `admin@mindcare.test` |

All seeded accounts use `MindCareDemo123!`. Keep each app in a separate browser tab. These addresses refer to the receiving laptop, which runs its own emulators; they do not connect to the developer's PC or a production database. The emulator UI is at http://127.0.0.1:4000.

## Update or stop

Stop the demo before updating. Press Ctrl+C and wait for Firebase's successful export message before closing the terminal. Source-launcher data is saved under `build/demo-runtime/demo-data` and imported on the next start. Force-closing can lose emulator changes.

```powershell
git pull --ff-only
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\demo\Start-Demo.ps1
```

The launcher rebuilds the apps on each start so pulled UI changes are included. It does not overwrite existing local keys/settings or clear saved demo data. A fresh clone starts with its own synthetic records. Do not run `flutter clean` or delete `build/demo-runtime` if you need those records.

## Check setup separately

Read-only prerequisite check:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\demo\Start-Demo.ps1 -CheckOnly
```

Build the apps without prompting for a key or starting backend/services:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\demo\Start-Demo.ps1 -BuildOnly
```

If ports are occupied, stop older MindCare services before starting another instance. If startup fails, inspect the terminal output and `build/demo-runtime/logs`. Rehearse this workflow on the receiving laptop before presenting. The tests establish synthetic demo behaviour; real email delivery, device push and production student use require separate verification. Review the [delivery record](reports/delivery-verification.md) for actual completed checks.
