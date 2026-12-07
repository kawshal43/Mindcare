/// Shared data layer for MindCare.
///
/// Houses live Firebase repository implementations (`src/firebase/`),
/// synthetic development mock implementations (`src/mock/`), data models,
/// mappers, data sources, and service wrappers.
library;

export 'src/firebase/firebase_connection.dart';
export 'src/firebase/admin_notifications.dart';
export 'src/firebase/mindcare_auth.dart';
export 'src/firebase/mindcare_messaging.dart';
export 'src/firebase/mindcare_push.dart';
export 'src/firebase/student_wellbeing.dart';
