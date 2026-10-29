class Notice {
  final String id;
  final String title;
  final String description;
  final String category;
  final String? imagePath;
  final String? imageUrl;
  final DateTime publishDate;
  final DateTime? expiryDate;
  final bool isFeatured;
  final DateTime? eventDate;
  final String status;

  const Notice({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.imagePath,
    this.imageUrl,
    required this.publishDate,
    this.expiryDate,
    this.isFeatured = false,
    this.eventDate,
    this.status = 'published',
  });

  bool get isNew {
    final now = DateTime.now();
    return now.difference(publishDate).inDays.abs() <= 30;
  }

  Notice copyWith({String? imageUrl}) => Notice(
    id: id,
    title: title,
    description: description,
    category: category,
    imagePath: imagePath,
    imageUrl: imageUrl ?? this.imageUrl,
    publishDate: publishDate,
    expiryDate: expiryDate,
    isFeatured: isFeatured,
    eventDate: eventDate,
    status: status,
  );

  factory Notice.fromMap(Map<String, dynamic> m) => Notice(
    id: m['id'] as String,
    title: m['title'] as String,
    description: m['description'] as String? ?? '',
    category: m['category'] as String? ?? 'General',
    imagePath: m['image_path'] as String?,
    publishDate: DateTime.parse(m['publish_date'] as String),
    expiryDate: m['expiry_date'] != null
        ? DateTime.parse(m['expiry_date'] as String)
        : null,
    isFeatured: m['is_featured'] as bool? ?? false,
    eventDate: m['event_date'] != null
        ? DateTime.parse(m['event_date'] as String)
        : null,
    status: m['status'] as String? ?? 'published',
  );
}
