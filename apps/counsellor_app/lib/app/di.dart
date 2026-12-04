/// Dependency injection container placeholder for the counsellor application.
///
/// Bind repository interfaces from `mindcare_core` to synthetic mock
/// implementations (`mindcare_data/src/mock`) during frontend development,
/// or live Firebase implementations (`mindcare_data/src/firebase`) once ready.
final class CounsellorDependencies {
  const CounsellorDependencies();
}
