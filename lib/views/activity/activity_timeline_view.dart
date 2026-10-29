import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../data/models/activity.dart';
import '../../core/utils/formatters.dart';

class ActivityTimelineView extends ConsumerStatefulWidget {
  const ActivityTimelineView({super.key});

  @override
  ConsumerState<ActivityTimelineView> createState() =>
      _ActivityTimelineViewState();
}

class _ActivityTimelineViewState extends ConsumerState<ActivityTimelineView> {
  String _selectedFilter = 'All';
  final List<String> _filters = [
    'All',
    'Bookings',
    'Donations',
    'Registration',
  ];

  @override
  Widget build(BuildContext context) {
    final activitiesAsync = ref.watch(myActivitiesProvider);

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
          'My Alumnus Journey',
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
          preferredSize: const Size.fromHeight(46),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final isSelected = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _selectedFilter = f),
                      selectedColor: AppColors.deepNavy,
                      backgroundColor: const Color(0xFFEDE9DE),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.charcoal,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        fontSize: 11.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.deepNavy
                              : Colors.transparent,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.heritageGold,
        onRefresh: () async {
          ref.invalidate(myActivitiesProvider);
          try {
            await ref.read(myActivitiesProvider.future);
          } catch (_) {}
        },
        child: activitiesAsync.when(
          data: (list) {
            final filtered = list.where((item) {
              if (_selectedFilter == 'Bookings') {
                return item.actionType.contains('booking');
              }
              if (_selectedFilter == 'Donations') {
                return item.actionType.contains('donation');
              }
              if (_selectedFilter == 'Registration') {
                return item.actionType.contains('registration');
              }
              return true;
            }).toList();

            if (filtered.isEmpty) {
              return ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 48,
                ),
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
                      Icons.history_edu,
                      size: 52,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'No Recorded Activities',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Your room bookings, campus visits, and endowment donations will be logged here chronologically.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                      height: 1.4,
                    ),
                  ),
                ],
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final item = filtered[i];
                return _TimelineItemTile(
                  item: item,
                  isLast: i == filtered.length - 1,
                );
              },
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.heritageGold),
          ),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.history_toggle_off_rounded,
                    size: 48,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to Sync Activities',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Check your internet connection or try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.deepNavy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => ref.invalidate(myActivitiesProvider),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelineItemTile extends StatelessWidget {
  const _TimelineItemTile({required this.item, required this.isLast});
  final ActivityItem item;
  final bool isLast;

  IconData _iconFor(String type) {
    if (type.contains('booking')) return Icons.hotel_outlined;
    if (type.contains('donation')) return Icons.volunteer_activism_outlined;
    if (type.contains('registration')) return Icons.verified_user_outlined;
    return Icons.circle_outlined;
  }

  Color _colorFor(String type) {
    if (type.contains('booking')) return AppColors.info;
    if (type.contains('donation')) return AppColors.heritageGold;
    if (type.contains('registration')) return AppColors.success;
    return AppColors.deepNavy;
  }

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(item.actionType);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline indicator
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.tint(color, 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.8),
                ),
                child: Icon(_iconFor(item.actionType), size: 18, color: color),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: const Color(0xFFDFD9CE),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),

          // Content Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x060B1F3A),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: AppColors.deepNavy,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF7F0),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Text(
                          fmtDate(item.createdAt),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.description,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.charcoalLight,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
