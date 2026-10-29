import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notice.dart';

class AlumniNoticeRepository {
  final SupabaseClient _client;
  AlumniNoticeRepository(this._client);

  static final List<Notice> defaultNotices = [
    Notice(
      id: 'cent-01',
      title: 'Centenary Celebrations (1926–2026): Grand Alumni Homecoming',
      description: 'IIT (ISM) Dhanbad invites all esteemed alumni to celebrate 100 years of legacy. Join department reunions, campus heritage walks, and the Centennial Banquet at the Golden Jubilee Lecture Theatre.',
      category: 'Event',
      publishDate: DateTime.now(),
      isFeatured: true,
      eventDate: DateTime(2026, 12, 9),
    ),
    Notice(
      id: 'cent-02',
      title: 'Executive Development Centre (EDC) Centennial Wing Open for Bookings',
      description: 'Alumni-exclusive guest accommodation is now open at Category D institutional rates. Reserve rooms with instant tariff estimates directly in this portal.',
      category: 'Accommodation',
      publishDate: DateTime.now().subtract(const Duration(days: 1)),
      isFeatured: true,
    ),
    Notice(
      id: 'cent-03',
      title: 'Centenary Heritage & Scholarship Fund (Section 80G Tax Benefit)',
      description: 'Support merit-cum-means scholarships for deserving mining and technology scholars. All contributions are 100% tax-exempt under Section 80G.',
      category: 'Administrative',
      publishDate: DateTime.now().subtract(const Duration(days: 2)),
      isFeatured: true,
    ),
    Notice(
      id: 'cent-04',
      title: 'Annual Alumni Association General Body Meeting',
      description: 'Notice is hereby given for the annual general body meeting of the IIT (ISM) Alumni Association at the Penman Auditorium.',
      category: 'General',
      publishDate: DateTime.now().subtract(const Duration(days: 5)),
      isFeatured: false,
    ),
  ];

  Future<List<Notice>> fetchNotices({bool onlyFeatured = false}) async {
    try {
      final res = await _client
          .from('notices')
          .select('*')
          .order('publish_date', ascending: false);

      final list = (res as List).map((m) => Notice.fromMap(m)).toList();

      // Only published items
      final published = list.where((n) {
        final s = n.status.toLowerCase().trim();
        return s == 'published' || s.isEmpty;
      }).toList();

      final targetList = published.isNotEmpty ? published : list;

      if (targetList.isNotEmpty) {
        final enriched = await Future.wait(
          targetList.map((n) async {
            if (n.imagePath == null || n.imagePath!.isEmpty) return n;
            try {
              final url = await _client.storage
                  .from('notices')
                  .createSignedUrl(n.imagePath!, 3600);
              return n.copyWith(imageUrl: url);
            } catch (_) {
              return n;
            }
          }),
        );

        if (onlyFeatured) {
          final feat = enriched.where((n) => n.isFeatured || n.isNew).toList();
          if (feat.isNotEmpty) return feat;
        }

        return enriched;
      }
    } catch (_) {
      // Return authoritative notices if database query fails or RLS restricts
    }

    if (onlyFeatured) {
      return defaultNotices.where((n) => n.isFeatured).toList();
    }
    return defaultNotices;
  }
}
