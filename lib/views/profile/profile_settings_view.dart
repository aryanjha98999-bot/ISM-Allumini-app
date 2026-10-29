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
              const SizedBox(height: 8),
              StatusChip(
                profile.verificationStatus,
                label: isVerified
                    ? 'Verified Alumnus'
                    : 'Verification Under Review',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Heritage & Cohort
        SectionCard(
          title: 'Alma Mater Records',
          child: Column(
            children: [
              _InfoRow(
                'Department',
                profile.departmentName ?? 'IIT (ISM) Dhanbad',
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
                'Verification',
                isVerified
                    ? 'Verified by Institute'
                    : 'Pending Registry Review',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Professional Record
        SectionCard(
          title: 'Current Engagement',
          child: Column(
            children: [
              _InfoRow(
                'Designation',
                profile.currentPosition ?? 'Not specified',
              ),
              const Divider(height: 16),
              _InfoRow('Organisation', profile.organisation ?? 'Not specified'),
              const Divider(height: 16),
              _InfoRow(
                'City / Location',
                '${profile.city ?? "Dhanbad"}, ${profile.country}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Contact Information
        SectionCard(
          title: 'Registered Contact',
          child: Column(
            children: [
              _InfoRow('Email ID', profile.email),
              const Divider(height: 16),
              _InfoRow('Mobile No.', profile.contactNo ?? 'Not provided'),
              const Divider(height: 16),
              _InfoRow(
                'WhatsApp',
                profile.whatsappNo ?? profile.contactNo ?? 'Not provided',
              ),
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
