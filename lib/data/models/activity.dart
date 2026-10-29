class ActivityItem {
  final String id;
  final String actionType;
  final String title;
  final String description;
  final String? referenceId;
  final DateTime createdAt;

  const ActivityItem({
    required this.id,
    required this.actionType,
    required this.title,
    required this.description,
    this.referenceId,
    required this.createdAt,
  });

  factory ActivityItem.fromMap(Map<String, dynamic> m) => ActivityItem(
    id: (m['id'] ?? '').toString(),
    actionType: (m['action_type'] ?? 'general').toString(),
    title: (m['title'] ?? 'Activity').toString(),
    description: (m['description'] ?? '').toString(),
    referenceId: m['reference_id'] as String?,
    createdAt: m['created_at'] != null
        ? DateTime.tryParse(m['created_at'].toString()) ?? DateTime.now()
        : DateTime.now(),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'action_type': actionType,
    'title': title,
    'description': description,
    'reference_id': referenceId,
    'created_at': createdAt.toIso8601String(),
  };
}

class DonationIntent {
  final String id;
  final String category;
  final num amount;
  final String status;
  final DateTime createdAt;

  const DonationIntent({
    required this.id,
    required this.category,
    required this.amount,
    required this.status,
    required this.createdAt,
  });

  factory DonationIntent.fromMap(Map<String, dynamic> m) => DonationIntent(
    id: (m['id'] ?? '').toString(),
    category: (m['category'] ?? 'General Fund').toString(),
    amount:
        (m['amount'] is num
            ? m['amount'] as num
            : num.tryParse(m['amount']?.toString() ?? '0')) ??
        0,
    status: (m['status'] ?? 'redirected').toString(),
    createdAt: m['created_at'] != null
        ? DateTime.tryParse(m['created_at'].toString()) ?? DateTime.now()
        : DateTime.now(),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'category': category,
    'amount': amount,
    'status': status,
    'created_at': createdAt.toIso8601String(),
  };
}
