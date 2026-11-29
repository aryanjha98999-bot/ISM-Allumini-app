import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../core/providers.dart';
import '../../data/models/alumni_profile.dart';

class ProfileSettingsView extends ConsumerWidget {
  const ProfileSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(alumniProfileProvider);
    final currentUser = ref.watch(supabaseClientProvider).auth.currentUser;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('My Alumnus Profile')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(alumniProfileProvider);
          try {
            await ref.read(alumniProfileProvider.future);
          } catch (_) {}
        },
        child: profileAsync.when(
          data: (profile) => _buildProfileBody(
            context,
            ref,
            profile ?? _synthesizeFallback(currentUser),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, st) =>
              _buildProfileBody(context, ref, _synthesizeFallback(currentUser)),
        ),
      ),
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
      addressLine: meta['address_line'] as String? ?? 'Dhanbad, Jharkhand',
      city: meta['city'] as String? ?? 'Dhanbad',
      state: meta['state'] as String? ?? 'Jharkhand',
      verificationStatus: meta['verification_status'] as String? ?? 'pending',
    );
  }

  Widget _buildProfileBody(
    BuildContext context,
    WidgetRef ref,
    AlumniProfile profile,
  ) {
    final isVerified = profile.isVerified;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Avatar & verification status
        Center(
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.heritageGold, width: 2.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x200B1F3A),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.deepNavy,
                  child: Text(
                    profile.fullName.isNotEmpty
                        ? profile.fullName[0].toUpperCase()
                        : 'A',
                    style: const TextStyle(
                      fontSize: 36,
                      color: AppColors.softGold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                profile.fullName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.deepNavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                profile.designationDisplay,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  StatusChip(
                    profile.verificationStatus,
                    label: isVerified
                        ? 'Verified Alumnus'
                        : 'Verification Under Review',
                  ),
                  if (profile.isRetired)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tint(AppColors.heritageGold, 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.heritageGold),
                      ),
                      child: const Text(
                        'Retired',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepNavy,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Heritage & Cohort (Item 5)
        SectionCard(
          title: 'Alma Mater Records',
          child: Column(
            children: [
              _InfoRow(
                'Degree / Cohort',
                profile.degreeDisplay,
              ),
              const Divider(height: 16),
              _InfoRow(
                'Passout Batch',
                profile.batchYear != null
                    ? 'Class of ${profile.batchYear}'
                    : 'Not specified',
              ),
              const Divider(height: 16),
              _InfoRow(
                'Admission No.',
                profile.admissionNo ?? 'Exempted / Unrecorded',
              ),
              const Divider(height: 16),
              _InfoRow(
                'Branch Status',
                profile.branchReviewStatus == 'pending'
                    ? 'Custom (Pending Review)'
                    : (profile.branchReviewStatus == 'approved'
                        ? 'Approved'
                        : 'Official'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Professional Record (Item 7)
        SectionCard(
          title: profile.isRetired
              ? 'Past Career (Retired)'
              : 'Current Engagement',
          child: Column(
            children: [
              _InfoRow(
                profile.isRetired ? 'Previous Role' : 'Designation',
                profile.currentPosition ?? 'Not specified',
              ),
              const Divider(height: 16),
              _InfoRow(
                profile.isRetired ? 'Retired From' : 'Organisation',
                profile.organisation ?? 'Not specified',
              ),
              if (profile.isRetired && profile.retirementYear != null) ...[
                const Divider(height: 16),
                _InfoRow(
                  'Retirement Year',
                  profile.retirementYear.toString(),
                ),
              ],
              const Divider(height: 16),
              _InfoRow(
                'Location',
                '${profile.city ?? "Dhanbad"}, ${profile.country}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Contact Information (Item 6)
        SectionCard(
          title: 'Contact Information',
          child: Column(
            children: [
              _InfoRow('Primary Email', profile.email),
              const Divider(height: 16),
              _InfoRow('Mobile Number', profile.contactNo ?? 'Not provided'),
              const Divider(height: 16),
              _InfoRow(
                'WhatsApp',
                profile.whatsappNo ?? profile.contactNo ?? 'Not provided',
              ),
              if (profile.altEmail != null && profile.altEmail!.isNotEmpty) ...[
                const Divider(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(
                      width: 120,
                      child: Text(
                        'Alternate Email',
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.altEmail!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tint(
                                profile.altEmailVerified
                                    ? AppColors.success
                                    : AppColors.warning,
                                0.15,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              profile.altEmailVerified
                                  ? 'Verified'
                                  : 'Unverified',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: profile.altEmailVerified
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              if (profile.altPhone != null && profile.altPhone!.isNotEmpty) ...[
                const Divider(height: 16),
                _InfoRow('Alternate Phone', profile.altPhone!),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Sign Out Button
        OutlinedButton.icon(
          onPressed: () async {
            await ref.read(authRepoProvider).signOut();
            if (context.mounted) context.go('/login');
          },
          icon: const Icon(Icons.logout, color: AppColors.error),
          label: const Text(
            'Sign Out from Alumni Portal',
            style: TextStyle(color: AppColors.error),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.error),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
