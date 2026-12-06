# AGENTS.md — MindCare

## Main rule: keep everything simple

MindCare is an OUSL university group project. Write straightforward Flutter/Dart code that the team can read, understand, maintain, and explain during a viva. Choose the simplest correct solution, not the most sophisticated solution or the shortest possible code.

## Before working

- Read the existing files, README, requirements, Figma references and Git branch.
- In analysis-only mode, do not create, edit or execute anything that changes the project.
- Implement only what the user explicitly requests.
- Respect the agreed folder structure and other team members' work.
- Ask before adding dependencies, changing architecture, or modifying shared interfaces.

## Coding style

- Use descriptive names such as studentName, moodScore, selectedDate and sendMessage.
- Prefer ordinary if/else, for loops, simple functions and straightforward classes.
- Prefer explicit, readable steps over clever one-liners, nested ternaries, complex chaining, or unnecessary generic types.
- Keep methods focused on one task. Extract repeated logic only when it makes the code easier to understand.
- Use ordinary Flutter widgets and layouts. Prefer StatefulWidget and setState for local state where appropriate; adopt shared state only when needed and agreed.
- Use simple constructors, built-in Dart collections and clear null handling.
- Follow standard Dart naming and formatting. Use const and final where appropriate.
- Avoid unnecessary abstractions, interfaces, factories, layers, design patterns, helper classes and packages.
- Do not put every screen into main.dart. Keep related screens and widgets in their respective feature folders.
- Do not deliberately introduce errors, inconsistent formatting or fake authorship.
- Code quality should be appropriate for a university project, not an overengineered enterprise system.

## Comments and documentation

- Use comments only where they explain a non-obvious reason, business rule, constraint or safety decision.
- Write short, plain-English comments.
- Do not narrate obvious lines of code or add repetitive section banners, promotional language, generic boilerplate, or lengthy explanations inside source files.
- Keep useful documentation for public interfaces, configuration and security-sensitive logic.
- Do not remove important existing comments, licenses or required attribution.
- Be transparent about AI assistance in accordance with university policy.

Good:
```dart
// Keep the student identity hidden in the counsellor view.
final displayName = 'Student $studentId';
```

Unnecessary:
```dart
// Set the loading variable to true.
isLoading = true;
```

## Readable code example

Prefer:
```dart
int getTotal(List<int> scores) {
  int total = 0;
  for (final score in scores) {
    total += score;
  }
  return total;
}
```

Avoid obscure or unnecessarily complicated alternatives. Idiomatic Dart methods are fine when they are easier to understand.

## Flutter UI

- Follow the provided MindCare Figma screens.
- Use a shared theme for colours, fonts and spacing.
- Keep layouts responsive and accessible.
- Build small reusable widgets when genuinely shared.
- Provide simple navigation, validation, loading, empty and error states.
- Do not add animations or features that were not requested.

## MindCare project boundaries

Follow the agreed modular structure: apps/student_app, apps/counsellor_app, apps/admin_dashboard, packages/mindcare_core, packages/mindcare_ui, packages/mindcare_data and backend. If the structure is not yet established, do not migrate it without explicit approval.

Kawshal's primary branch is kawshal/counsellor-side-ui. Focus on the counsellor frontend unless instructed otherwise. Use synthetic mock data until backend integration is available. Do not claim mock features are live.

## Security and correctness

Simplicity must not weaken privacy, authentication, authorization, or reliability.

- Use Firebase Authentication; never store raw passwords.
- Enforce access restrictions through backend rules, not just the UI.
- Do not expose secrets or privileged API keys.
- Do not log sensitive student messages, mood records or session notes.
- Do not send real student data to external AI services without an approved privacy design.
- Risk alerts require human review. Do not present AI as a diagnosis or guarantee instant support.
- Handle errors, null values and invalid input clearly.

## Testing and Git

- Write small, understandable tests for important behavior.
- Run dart format, flutter analyze and relevant flutter test commands after authorized changes when available.
- Report actual test results; do not claim tests passed if not run.
- Never overwrite unrelated work, change branches, commit or push without authorization.
- Keep changes small and focused.

## Explain every change

After implementation, give a short summary of:
1. Files changed.
2. What the code does in plain English.
3. How the important logic works.
4. How to run or test it.
5. Any limitations or unfinished work.

If the team cannot explain a solution, simplify it or provide a clear explanation before proceeding.

## Final check

Before delivering code, ask:
- Is this the simplest correct implementation?
- Can a student explain it during a viva?
- Are the names and flow clear?
- Are comments useful rather than repetitive?
- Is the code safe, tested and consistent with the project?

If not, improve it before delivery.
