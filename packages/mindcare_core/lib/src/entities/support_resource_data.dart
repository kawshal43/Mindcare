/// Content stored in a support resource document.
///
/// Firestore lets admins manage drafts and published resources. Active
/// students can read published resources. Keep private student information
/// out of resource content, including drafts.
class SupportResourceData {
  const SupportResourceData({
    required this.title,
    required this.description,
    required this.category,
    this.link = '',
    this.published = false,
  });

  /// Reads content from a Firestore document, leaving metadata to the adapter.
  ///
  /// Stored documents use an empty string for an omitted link and an explicit
  /// boolean for publication. The constructor defaults apply to new drafts.
  factory SupportResourceData.fromMap(Map<String, Object?> data) {
    return SupportResourceData(
      title: data['title'] as String,
      description: data['description'] as String,
      category: data['category'] as String,
      link: data['link'] as String,
      published: data['published'] as bool,
    );
  }

  final String title;
  final String description;
  final String category;
  final String link;

  /// A resource becomes eligible for the student feed when this is true.
  final bool published;

  /// Serializes the content fields. The data adapter supplies the document ID
  /// and server timestamp separately.
  Map<String, Object> toMap() {
    return {
      'title': title,
      'description': description,
      'category': category,
      'link': link,
      'published': published,
    };
  }
}
