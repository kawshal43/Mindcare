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
///
/// For example, 18:30 UTC is the start of the next campus day. The result
/// uses midnight UTC as a date marker for charts and comparisons.
DateTime campusDay(DateTime time) {
  final local = toCampusTime(time);
  return DateTime.utc(local.year, local.month, local.day);
}

/// Reads and writes student-owned wellbeing records and reads published resources.
class StudentWellbeing {
  StudentWellbeing({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseConnection.firestore,
        _functions = functions ?? FirebaseConnection.functions;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      _firestore.collection('userProfiles').doc(uid);

  /// Watches the student's check-ins, newest campus date first.
  ///
  /// The document ID holds the campus date. Each stored score is converted
  /// back to a picker index, and an empty reflection remains an empty string.
  Stream<List<MoodEntry>> watchMoods(String uid) {
    return _profile(uid).collection('dailyMoods').snapshots().map((snapshot) {
      final entries = <MoodEntry>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final date = DateTime.tryParse('${doc.id}T00:00:00Z');
        final score = data['score'];
        final reflection = data['reflection'];
        if (date == null ||
            score is! num ||
            score < 1 ||
            score > 5 ||
            score != score.roundToDouble()) {
          continue;
        }
        entries.add((
          date: date,
          mood: MoodScore.fromScore(score.toInt()).index,
          reflection: reflection is String ? reflection : '',
        ));
      }
      entries.sort((first, second) => second.date.compareTo(first.date));
      return entries;
    });
  }

  /// Sends a picker index as a daily score and accepts an empty [reflection].
  ///
  /// An out-of-range [mood] fails before the request is sent. The callable
  /// uses the signed-in student and its own clock to replace that day's record.
  Future<void> saveMood(int mood, String reflection) async {
    await _functions.httpsCallable('saveDailyMood').call({
      'score': MoodScore.values[mood].score,
      'reflection': reflection,
    });
  }

  /// Watches the student's journal entries, newest creation time first.
  ///
  /// Waits for the server creation timestamp before showing a new entry.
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

  /// Watches published resources in title order.
  ///
  /// The query must include `published == true` to match the Firestore rule
  /// for active students. Drafts are filtered before documents are returned.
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

  /// Generates an ID before saving so a retry can target the same entry.
  String newJournalId(String uid) =>
      _profile(uid).collection('journals').doc().id;

  /// Saves an entry with its assigned ID and preserves its original creation time.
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
