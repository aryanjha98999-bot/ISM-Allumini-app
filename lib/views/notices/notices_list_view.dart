import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../data/models/notice.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/alumni_notice_repository.dart';

class NoticesListView extends ConsumerStatefulWidget {
  const NoticesListView({super.key});

  @override
  ConsumerState<NoticesListView> createState() => _NoticesListViewState();
}

class _NoticesListViewState extends ConsumerState<NoticesListView> {
  String _search = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Events',
    'Circulars',
    'Announcements',
    'Alumni Meets',
    'Centenary',
  ];

  @override
  Widget build(BuildContext context) {
    final noticesAsync = ref.watch(allNoticesProvider);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => ref.read(navigationProvider.notifier).switchTab(0),
        ),
        title: const Text(
          'Notices & Events',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.deepNavy,
            letterSpacing: 0.1,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: CentenaryRibbon(compact: true),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(88),
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Column(
              children: [
                SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (v) =>
                        setState(() => _search = v.trim().toLowerCase()),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search notices or events...',
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                        color: AppColors.deepNavy,
                      ),
                      filled: true,
                      fillColor: AppColors.ivory,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 0,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.deepNavy,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((c) {
                      final selected = _selectedCategory == c;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = c),
                          selectedColor: AppColors.deepNavy,
                          backgroundColor: const Color(0xFFEDE9DE),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppColors.charcoal,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontSize: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: selected
                                  ? AppColors.deepNavy
                                  : Colors.transparent,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.heritageGold,
        onRefresh: () async {
          ref.invalidate(allNoticesProvider);
          ref.invalidate(heroNoticesProvider);
          try {
            await ref.read(allNoticesProvider.future);
          } catch (_) {}
        },
        child: noticesAsync.when(
          data: (notices) => _buildNoticeList(notices),
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.heritageGold),
          ),
          error: (err, _) =>
              _buildNoticeList(AlumniNoticeRepository.defaultNotices),
        ),
      ),
    );
  }

  Widget _buildNoticeList(List<Notice> notices) {
    final filtered = notices.where((n) {
      final matchSearch =
          n.title.toLowerCase().contains(_search) ||
          n.description.toLowerCase().contains(_search);
      final matchCat =
          _selectedCategory == 'All' || n.category == _selectedCategory;
      return matchSearch && matchCat;
    }).toList();

    if (filtered.isEmpty) {
      return ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F4EA),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.heritageGold.withAlpha(120),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              size: 52,
              color: AppColors.deepNavy,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'No Notices Found',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: AppColors.deepNavy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'No published announcements or events match your active search and category filters.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final n = filtered[i];
        return _PrestigeNoticeCard(notice: n);
      },
    );
  }
}

class _PrestigeNoticeCard extends StatelessWidget {
  const _PrestigeNoticeCard({required this.notice});
  final Notice notice;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: notice.isNew
              ? AppColors.heritageGold.withAlpha(180)
              : AppColors.line,
          width: notice.isNew ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060B1F3A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/notices/${notice.id}', extra: notice),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F4EA),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: notice.imageUrl != null
                        ? Image.network(
                            notice.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (ctx, err, stack) => const Center(
                              child: Icon(
                                Icons.campaign,
                                color: AppColors.heritageGold,
                                size: 28,
                              ),
                            ),
                          )
                        : const Center(
                            child: Icon(
                              Icons.campaign,
                              color: AppColors.heritageGold,
                              size: 28,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (notice.isNew) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.heritageGold,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 9,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            notice.category.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.muted,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            fmtDate(notice.publishDate),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        notice.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.deepNavy,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        notice.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
