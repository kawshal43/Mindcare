import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'firebase_connection.dart';

typedef MoodEntry = ({DateTime date, int mood, String reflection});
typedef JournalEntry = ({
  String? id,
  DateTime date,
  String title,
  String body,
  int mood,
});

DateTime campusDay(DateTime time) {
  final local = time.toUtc().add(const Duration(hours: 5, minutes: 30));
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
                  mood: (doc.data()['score'] as int) - 1,
                  reflection: doc.data()['reflection'] as String,
                ),
            ]);
  }

  Future<void> saveMood(int mood, String reflection) async {
    await _functions.httpsCallable('saveDailyMood').call({
      'score': mood + 1,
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
      final resources = [
        for (final doc in snapshot.docs)
          (
            title: doc.data()['title'] as String,
            description: doc.data()['description'] as String,
            category: doc.data()['category'] as String,
            link: doc.data()['link'] as String,
          ),
      ];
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
