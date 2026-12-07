import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';

void main() {
  for (final (pickerIndex, score) in [(0, 1), (4, 5)]) {
    test('sends score $score with an empty reflection', () async {
      final functions = _Functions();
      final wellbeing = StudentWellbeing(
        firestore: _Firestore([]),
        functions: functions,
      );

      await wellbeing.saveMood(pickerIndex, '');

      expect(functions.calls, [
        {'score': score, 'reflection': ''},
      ]);
    });
  }

  test('does not send invalid picker indexes to the mood callable', () async {
    final functions = _Functions();
    final wellbeing = StudentWellbeing(
      firestore: _Firestore([]),
      functions: functions,
    );

    await expectLater(wellbeing.saveMood(-1, ''), throwsRangeError);
    await expectLater(wellbeing.saveMood(5, ''), throwsRangeError);
    expect(functions.calls, isEmpty);
  });

  test('campus day changes at Sri Lanka midnight', () {
    expect(campusDay(DateTime.utc(2026, 12, 7, 18, 29)),
        DateTime.utc(2026, 12, 7));
    expect(campusDay(DateTime.utc(2026, 12, 7, 18, 30)),
        DateTime.utc(2026, 12, 8));
  });

  test('student resource query returns published items in title order',
      () async {
    final wellbeing = StudentWellbeing(
      firestore: _Firestore([
        _resource('Workshop information', published: true),
        _resource('Draft handout', published: false),
        _resource('Campus guide', published: true),
      ]),
      functions: _Functions(),
    );

    final resources = await wellbeing.watchPublishedResources().first;

    expect(resources.map((resource) => resource.title),
        ['Campus guide', 'Workshop information']);
  });

  test('student resource query is empty when every resource is a draft',
      () async {
    final wellbeing = StudentWellbeing(
      firestore: _Firestore([_resource('Draft handout', published: false)]),
      functions: _Functions(),
    );

    expect(await wellbeing.watchPublishedResources().first, isEmpty);
  });
}

Map<String, dynamic> _resource(String title, {required bool published}) {
  return {
    'title': title,
    'description': 'Synthetic support resource for testing.',
    'category': 'Study support',
    'link': '',
    'published': published,
  };
}

class _Functions extends Fake implements FirebaseFunctions {
  final calls = <Object?>[];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    expect(name, 'saveDailyMood');
    return _MoodCallable(calls);
  }
}

class _MoodCallable extends Fake implements HttpsCallable {
  _MoodCallable(this.calls);

  final List<Object?> calls;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    calls.add(parameters);
    return _CallableResult<T>();
  }
}

class _CallableResult<T> extends Fake implements HttpsCallableResult<T> {}

class _Firestore extends Fake implements FirebaseFirestore {
  _Firestore(this.resources);

  final List<Map<String, dynamic>> resources;

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    expect(collectionPath, 'supportResources');
    return _ResourceCollection(resources);
  }
}

// FlutterFire marks Query as sealed. This fake checks the filter locally.
// ignore: subtype_of_sealed_class
class _ResourceCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _ResourceCollection(this.resources, {this.hasPublicationFilter = false});

  final List<Map<String, dynamic>> resources;
  final bool hasPublicationFilter;

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    expect(field, 'published');
    expect(isEqualTo, true);
    return _ResourceCollection(
      resources.where((resource) => resource[field] == isEqualTo).toList(),
      hasPublicationFilter: true,
    );
  }

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    expect(hasPublicationFilter, isTrue);
    return Stream.value(_ResourceSnapshot(resources));
  }
}

class _ResourceSnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  _ResourceSnapshot(List<Map<String, dynamic>> resources)
      : docs = [for (final resource in resources) _ResourceDocument(resource)];

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

// FlutterFire marks document snapshots as sealed. This fake supplies fixture data.
// ignore: subtype_of_sealed_class
class _ResourceDocument extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _ResourceDocument(this.resource);

  final Map<String, dynamic> resource;

  @override
  Map<String, dynamic> data() => resource;
}
