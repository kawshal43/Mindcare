import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:mindcare_core/mindcare_core.dart';

import 'firebase_connection.dart';

/// A private check-in and optional reflection owned by an active student.
///
/// [MoodScore] maps the zero-based `mood` index to the stored 1–5 score.
typedef MoodEntry = ({DateTime date, int mood, String reflection});

/// A private note that only its active student owner can read or edit.
///
/// The journal stores the zero-based [MoodScore] index or `-1` for no mood.
typedef JournalEntry = ({
  String? id,
  DateTime date,
  String title,
  String body,
  int mood,
});

/// Returns the Sri Lanka calendar date as a UTC date-only value for comparison.
DateTime campusDay(DateTime time) {
  final local = toCampusTime(time);
  return DateTime.utc(local.year, local.month, local.day);
}

class StudentWellbeing {
  StudentWellbeing({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseConnection.firestore,
        _functions = functions ?? FirebaseConnection.functions;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      _firestore.collection('userProfiles').doc(uid);

  Stream<List<MoodEntry>> watchMoods(String uid) {
    return _profile(uid)
        .collection('dailyMoods')
        .orderBy(FieldPath.documentId, descending: true)
        .snapshots()
        .map((snapshot) => [
              for (final doc in snapshot.docs)
                (
                  date: DateTime.parse('${doc.id}T00:00:00Z'),
                  mood: MoodScore.fromScore(doc.data()['score'] as int).index,
                  reflection: doc.data()['reflection'] as String,
                ),
            ]);
  }

  /// The callable checks ownership and assigns the day using its own clock.
  Future<void> saveMood(int mood, String reflection) async {
    await _functions.httpsCallable('saveDailyMood').call({
      'score': MoodScore.values[mood].score,
      'reflection': reflection,
    });
  }

  Stream<List<JournalEntry>> watchJournals(String uid) {
    return _profile(uid)
        .collection('journals')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => [
              for (final doc in snapshot.docs)
                if (doc.data()['createdAt'] is Timestamp)
                  (
                    id: doc.id,
                    date: (doc.data()['createdAt'] as Timestamp).toDate(),
                    title: doc.data()['title'] as String,
                    body: doc.data()['body'] as String,
                    mood: doc.data()['mood'] as int,
                  ),
            ]);
  }

  /// Loads published content for active students as allowed by Firestore.
  Stream<
      List<
          ({
            String title,
            String description,
            String category,
            String link
          })>> watchPublishedResources() {
    return _firestore
        .collection('supportResources')
        .where('published', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final resources = snapshot.docs.map((doc) {
        final resource = SupportResourceData.fromMap(doc.data());
        return (
          title: resource.title,
          description: resource.description,
          category: resource.category,
          link: resource.link,
        );
      }).toList();
      return resources..sort((a, b) => a.title.compareTo(b.title));
    });
  }

  String newJournalId(String uid) =>
      _profile(uid).collection('journals').doc().id;

  Future<void> saveJournal(String uid, JournalEntry entry) async {
    final doc = _profile(uid).collection('journals').doc(entry.id!);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(doc);
      final values = <String, dynamic>{
        'title': entry.title,
        'body': entry.body,
        'mood': entry.mood,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (!existing.exists) {
        values['createdAt'] = FieldValue.serverTimestamp();
      }
      transaction.set(doc, values, SetOptions(merge: true));
    });
  }
}
