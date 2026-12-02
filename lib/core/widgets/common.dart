import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
export 'password_field.dart';

class CentenaryRibbon extends StatelessWidget {
  const CentenaryRibbon({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 4 : 8,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.deepNavy, AppColors.royalNavy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.heritageGold, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x180B1F3A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.workspace_premium,
            color: AppColors.heritageGold,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text(
            compact
                ? '100 YEARS • 1926–2026'
                : '100 YEARS OF LEGACY • 1926–2026',
            style: TextStyle(
              color: AppColors.softGold,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              fontSize: compact ? 11 : 12,
            ),
          ),
        ],
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 48,
    this.onDark = false,
    this.showGlow = true,
  });

  final double size;
  final bool onDark;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.heritageGold,
          width: size > 64 ? 2.5 : 1.5,
        ),
        boxShadow: [
          if (showGlow)
            BoxShadow(
              color: onDark
                  ? const Color(0x40C9A24B) // soft gold halo on dark
                  : const Color(
                      0x200B1F3A,
                    ), // refined navy drop shadow on light
              blurRadius: size > 64 ? 14 : 8,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/branding/logo.png',
        fit: BoxFit.cover,
        errorBuilder: (ctx, err, stack) => Center(
          child: Text(
            'ISM',
            style: TextStyle(
              color: AppColors.deepNavy,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.30,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}

class BrandCrestHeader extends StatelessWidget {
  const BrandCrestHeader({
    super.key,
    this.logoSize = 72,
    this.showSubtitle = true,
    this.onDark = false,
  });

  final double logoSize;
  final bool showSubtitle;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: logoSize, onDark: onDark),
        const SizedBox(height: 12),
        const CentenaryRibbon(compact: true),
        const SizedBox(height: 10),
        Text(
          'IIT (ISM) DHANBAD',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            color: onDark ? Colors.white : AppColors.deepNavy,
          ),
        ),
        if (showSubtitle) ...[
          const SizedBox(height: 4),
          Text(
            'Alumni Association • Centenary 1926–2026',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.4,
              color: onDark ? AppColors.softGold : AppColors.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.label});
  final String status;
  final String? label;

  static Color colorFor(String s) {
    switch (s.trim().toLowerCase()) {
      case 'approved':
      case 'confirmed':
      case 'verified':
      case 'published':
      case 'completed':
      case 'checked_in':
      case 'checked_out':
        return AppColors.success;
      case 'rejected':
      case 'rejected_by_edc':
      case 'rejected_by_dean':
        return AppColors.error;
      case 'cancelled':
      case 'cancelled_by_user':
      case 'cancelled_by_edc':
      case 'cancelled_by_dean':
        return AppColors.muted;
      case 'submitted':
      case 'pending':
      case 'pending_edc':
      case 'awaiting_approval_edc':
      case 'awaiting_approval':
      case 'pending_dean':
      case 'approved_by_dean':
      case 'dean_approved':
      case 'draft':
      default:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    final text = label ?? status.toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.tint(c, 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.tint(c, 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          Text(
            text,
            style: TextStyle(
              color: c,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060B1F3A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.deepNavy,
                            ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class AlumniMembershipCard extends StatelessWidget {
  const AlumniMembershipCard({
    super.key,
    required this.fullName,
    required this.department,
    this.batchYear,
    this.admissionNo,
    this.isVerified = true,
    this.onTap,
  });

  final String fullName;
  final String department;
  final int? batchYear;
  final String? admissionNo;
  final bool isVerified;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF07182E), Color(0xFF0F2C54), Color(0xFF091B33)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: const Color(0xFFC9A24B).withAlpha(160),
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3507182E),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
          BoxShadow(
            color: Color(0x18C9A24B),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              // Subtle background watermark logo
              Positioned(
                right: -25,
                bottom: -30,
                child: Opacity(
                  opacity: 0.08,
                  child: Image.asset(
                    'assets/branding/logo.png',
                    width: 220,
                    height: 220,
                    fit: BoxFit.contain,
                  ),
                ),
              ),

              // Card Content
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Bar: Centenary Ribbon & Verified Seal
                    Row(
                      children: [
                        const CentenaryRibbon(compact: true),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isVerified
                                ? const Color(0x282E7D5B)
                                : const Color(0x28C98A1B),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isVerified
                                  ? const Color(0xFF4EAE80)
                                  : const Color(0xFFDFBA6B),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isVerified
                                    ? Icons.verified
                                    : Icons.hourglass_top,
                                size: 12,
                                color: isVerified
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFFFDE68A),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isVerified ? 'VERIFIED' : 'PENDING',
                                style: TextStyle(
                                  color: isVerified
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFDE68A),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Alumnus Name
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 3),

                    // Institute Wordmark
                    const Text(
                      'IIT (INDIAN SCHOOL OF MINES) DHANBAD',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: Color(0xFFDFBA6B),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Divider Hairline
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFC9A24B).withAlpha(180),
                            const Color(0xFFC9A24B).withAlpha(40),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Bottom Row: Batch & Department Chips
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x30FFFFFF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0x30DFBA6B)),
                          ),
                          child: Text(
                            batchYear != null
                                ? 'Class of $batchYear'
                                : 'Centenary Class',
                            style: const TextStyle(
                              color: Color(0xFFF9F5EA),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            department,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFD1D5DB),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
