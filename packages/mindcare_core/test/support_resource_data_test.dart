import 'package:mindcare_core/mindcare_core.dart';
import 'package:test/test.dart';

void main() {
  test('reads and writes the stored fields of a published resource', () {
    final data = {
      'title': 'Study support',
      'description': 'Ways to plan a study break.',
      'category': 'Academic Support',
      'link': 'https://example.test/study',
      'published': true,
    };

    final resource = SupportResourceData.fromMap(data);

    expect(resource.title, data['title']);
    expect(resource.description, data['description']);
    expect(resource.category, data['category']);
    expect(resource.link, data['link']);
    expect(resource.published, isTrue);
    expect(resource.toMap(), data);
  });

  test('a new resource serializes as a draft with an empty optional link', () {
    const resource = SupportResourceData(
      title: 'Study support',
      description: 'Ways to plan a study break.',
      category: 'Academic Support',
    );

    expect(resource.toMap(), {
      'title': 'Study support',
      'description': 'Ways to plan a study break.',
      'category': 'Academic Support',
      'link': '',
      'published': false,
    });
  });

  test('reads a stored draft without a link and leaves out document metadata',
      () {
    final data = {
      'title': 'Study support',
      'description': 'Ways to plan a study break.',
      'category': 'Academic Support',
      'link': '',
      'published': false,
      'updatedAt': DateTime.utc(2026, 12, 7),
    };

    final resource = SupportResourceData.fromMap(data);
    expect(resource.published, isFalse);
    expect(resource.link, isEmpty);
    expect(resource.toMap().containsKey('updatedAt'), isFalse);
  });

  test('requires a boolean publication flag in stored resource data', () {
    final data = {
      'title': 'Study support',
      'description': 'Ways to plan a study break.',
      'category': 'Academic Support',
      'link': '',
    };

    expect(() => SupportResourceData.fromMap(data), throwsA(isA<TypeError>()));
    data['published'] = 'true';
    expect(() => SupportResourceData.fromMap(data), throwsA(isA<TypeError>()));
  });
}
