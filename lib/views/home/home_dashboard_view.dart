import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/verification_guard.dart';
import '../../core/providers.dart';
import '../../data/models/notice.dart';
import '../../data/models/alumni_profile.dart';
import '../../core/utils/formatters.dart';

class HomeDashboardView extends ConsumerWidget {
  const HomeDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(alumniProfileProvider);
    final heroNoticesAsync = ref.watch(heroNoticesProvider);
    final currentUser = ref.watch(supabaseClientProvider).auth.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFFBF9F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(size: 40, onDark: false),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'IIT (ISM) DHANBAD',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: AppColors.deepNavy,
                  ),
                ),
                Text(
                  'Centenary Alumni Association (1926–2026)',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFFC9A24B),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFC9A24B), width: 1.5),
            ),
            child: IconButton(
              tooltip: 'My Alumnus Identity',
              icon: const Icon(
                Icons.account_circle,
                color: AppColors.deepNavy,
                size: 26,
              ),
              onPressed: () => context.push('/profile'),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(alumniProfileProvider);
          ref.invalidate(heroNoticesProvider);
          ref.invalidate(allNoticesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          children: [
            if (profileAsync.asData?.value?.verificationStatus != null &&
                profileAsync.asData?.value?.verificationStatus != 'verified') ...[
              const VerificationPendingBanner(),
              const SizedBox(height: 12),
            ],
            // 1. Prestigious Alumni Membership Card
            profileAsync.when(
              data: (profile) => _buildHeroPassportCard(
                context,
                profile ?? _synthesizeFallback(currentUser),
              ),
              loading: () => Container(
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.deepNavy,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.heritageGold,
                  ),
                ),
              ),
              error: (err, st) => _buildHeroPassportCard(
                context,
                _synthesizeFallback(currentUser),
              ),
            ),
            const SizedBox(height: 22),

            // 2. Section Header: Centenary Highlights
            Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.heritageGold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Centenary Highlights & Circulars',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepNavy,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => context.go('/notices'),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style: TextStyle(
                          color: AppColors.heritageGold,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        size: 12,
                        color: AppColors.heritageGold,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 3. Editorial Hero Carousel
            heroNoticesAsync.when(
              data: (notices) => _HeroNoticeCarousel(notices: notices),
              loading: () => Container(
                height: 190,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.heritageGold,
                  ),
                ),
              ),
              error: (err, st) => _HeroNoticeCarousel(notices: const []),
            ),
            const SizedBox(height: 24),

            // 4. Quick Services (2x2 Bespoke Grid)
            Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.heritageGold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Exclusive Alumni Services',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepNavy,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _PrestigeServiceCard(
                    title: 'Book Stay',
                    subtitle: 'Executive Development Centre',
                    tag: 'Category D Rates',
                    icon: Icons.hotel_rounded,
                    gradientColors: const [
                      Color(0xFF0F2D54),
                      Color(0xFF0B1F3A),
                    ],
                    onTap: () {
                      if (VerificationGuard.check(context, ref)) {
                        context.go('/booking');
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _PrestigeServiceCard(
                    title: 'Give Back',
                    subtitle: 'Centenary Philanthropy',
                    tag: '100% 80G Tax-Exempt',
                    icon: Icons.volunteer_activism_rounded,
                    gradientColors: const [
                      Color(0xFF2C2517),
                      Color(0xFF1C170E),
                    ],
                    accentColor: const Color(0xFFDFBA6B),
                    onTap: () {
                      if (VerificationGuard.check(context, ref)) {
                        context.go('/donate');
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _PrestigeServiceCard(
                    title: 'All Notices',
                    subtitle: 'Circulars & Media',
                    tag: 'Official Releases',
                    icon: Icons.campaign_rounded,
                    gradientColors: const [
                      Color(0xFF1E293B),
                      Color(0xFF0F172A),
                    ],
                    onTap: () => context.go('/notices'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _PrestigeServiceCard(
                    title: 'My Journey',
                    subtitle: 'Requisitions & History',
                    tag: 'Allotment Tracker',
                    icon: Icons.auto_stories_rounded,
                    gradientColors: const [
                      Color(0xFF192A45),
                      Color(0xFF0E1A2D),
                    ],
                    onTap: () => context.go('/activity'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 5. Centenary Spotlight (1926–2026 Heritage Banner)
            _CentenaryHeritageSpotlight(
              onExplore: () => _showCentenaryTimelineModal(context),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroPassportCard(BuildContext context, AlumniProfile profile) {
    return AlumniMembershipCard(
      fullName: profile.fullName,
      department: profile.degreeDisplay,
      batchYear: profile.batchYear,
      admissionNo: profile.admissionNo,
      isVerified: profile.isVerified,
      onTap: () => context.push('/profile'),
    );
  }

  AlumniProfile _synthesizeFallback(dynamic user) {
    final meta = (user?.userMetadata as Map<String, dynamic>?) ?? {};
    final fullName =
        meta['full_name'] as String? ??
        user?.email?.split('@').first ??
        'Alumnus';
    return AlumniProfile(
      id: user?.id ?? '',
      fullName: fullName,
      email: user?.email ?? '',
      admissionNo: meta['admission_no'] as String?,
      contactNo: meta['contact_no'] as String?,
      whatsappNo: meta['whatsapp_no'] as String?,
      departmentName: meta['department_id'] as String? ?? 'IIT (ISM) Dhanbad',
      batchYear:
          (meta['batch_year'] is int
              ? meta['batch_year'] as int
              : int.tryParse(meta['batch_year']?.toString() ?? '')) ??
          2020,
      currentPosition: meta['current_position'] as String? ?? 'Alumnus',
      organisation: meta['organisation'] as String? ?? 'IIT (ISM) Dhanbad',
      verificationStatus: meta['verification_status'] as String? ?? 'pending',
    );
  }

  void _showCentenaryTimelineModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFF07172C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: Color(0xFFC9A24B), width: 1.5)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: const [
                BrandMark(size: 48, onDark: true),
                SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '100 YEARS OF LEGACY',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFDFBA6B),
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      '1926–2026 Centenary Chronicle',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(color: Color(0x35C9A24B)),
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                children: const [
                  _HeritageMilestone(
                    year: '1926',
                    title: 'Establishment by Lord Irwin',
                    desc: 'Founded on 9th December 1926 as the Indian School of Mines to provide high-calibre education in mining and earth sciences.',
                  ),
                  _HeritageMilestone(
                    year: '1957',
                    title: 'Petroleum & Mining Machinery',
                    desc: 'Pioneered Asia\'s first university-level Petroleum Engineering and Mining Machinery programs to power modern India.',
                  ),
                  _HeritageMilestone(
                    year: '1997',
                    title: 'Deemed University Status',
                    desc: 'Expanded into comprehensive multidisciplinary engineering, applied sciences, and industrial management.',
                  ),
                  _HeritageMilestone(
                    year: '2016',
                    title: 'Converted to IIT',
                    desc: 'Officially recognized as an Institute of National Importance: Indian Institute of Technology (ISM) Dhanbad.',
                  ),
                  _HeritageMilestone(
                    year: '2026',
                    title: 'Centenary Celebrations',
                    desc: 'A century of global leadership, 50,000+ alumni worldwide, and a bold vision for the next century of innovation.',
                    isLast: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrestigeServiceCard extends StatelessWidget {
  const _PrestigeServiceCard({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.icon,
    required this.gradientColors,
    this.accentColor = const Color(0xFFC9A24B),
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String tag;
  final IconData icon;
  final List<Color> gradientColors;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accentColor.withAlpha(90), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withAlpha(80),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: accentColor.withAlpha(40),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accentColor.withAlpha(120),
                          width: 1,
                        ),
                      ),
                      child: Icon(icon, color: accentColor, size: 20),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withAlpha(180),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CentenaryHeritageSpotlight extends StatelessWidget {
  const _CentenaryHeritageSpotlight({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1F3A), Color(0xFF14345F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFFC9A24B), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x250B1F3A),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onExplore,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    CentenaryRibbon(compact: true),
                    Spacer(),
                    Icon(Icons.history_edu, color: Color(0xFFDFBA6B)),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'A Century of Mining, Technology & Heritage',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Explore the 100-year historical journey of IIT (ISM) Dhanbad from 1926 to 2026. Discover archive photos, campus milestones, and centenary initiatives.',
                  style: TextStyle(
                    color: Color(0xFFD1D5DB),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: const [
                    Text(
                      'Explore Centenary Timeline',
                      style: TextStyle(
                        color: Color(0xFFDFBA6B),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward,
                      size: 14,
                      color: Color(0xFFDFBA6B),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeritageMilestone extends StatelessWidget {
  const _HeritageMilestone({
    required this.year,
    required this.title,
    required this.desc,
    this.isLast = false,
  });

  final String year;
  final String title;
  final String desc;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFC9A24B),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                year,
                style: const TextStyle(
                  color: Color(0xFF07172C),
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                ),
              ),
            ),
            if (!isLast)
              Container(width: 2, height: 54, color: const Color(0x40C9A24B)),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroNoticeCarousel extends StatefulWidget {
  const _HeroNoticeCarousel({required this.notices});
  final List<Notice> notices;

  @override
  State<_HeroNoticeCarousel> createState() => _HeroNoticeCarouselState();
}

class _HeroNoticeCarouselState extends State<_HeroNoticeCarousel> {
  final PageController _controller = PageController();
  int _active = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.notices.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (_controller.hasClients) {
          final next = (_active + 1) % widget.notices.length;
          _controller.animateToPage(
            next,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.notices.isEmpty) {
      return Container(
        height: 185,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x35C9A24B)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080B1F3A),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(
                Icons.campaign_outlined,
                color: AppColors.heritageGold,
                size: 40,
              ),
              SizedBox(height: 10),
              Text(
                'Welcome to the Centenary Celebrations (1926–2026)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.deepNavy,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Stay updated with centenary milestones and department circulars.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 195,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.notices.length,
            onPageChanged: (i) => setState(() => _active = i),
            itemBuilder: (context, i) {
              final n = widget.notices[i];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  onTap: () => context.go('/notices'),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0x40C9A24B),
                        width: 1.2,
                      ),
                      color: const Color(0xFF0B1F3A),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x180B1F3A),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (n.imageUrl != null)
                          Image.network(
                            n.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (ctx, err, stack) =>
                                Container(color: AppColors.deepNavy),
                          )
                        else
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF0B1F3A), Color(0xFF143058)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        // Dark gradient scrim
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withAlpha(220),
                              ],
                            ),
                          ),
                        ),
                        // Text Overlay
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFC9A24B),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      n.category.toUpperCase(),
                                      style: const TextStyle(
                                        color: Color(0xFF07172C),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    fmtDate(n.publishDate),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                n.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.notices.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: _active == i ? 18 : 6,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(
                color: _active == i ? AppColors.heritageGold : AppColors.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
