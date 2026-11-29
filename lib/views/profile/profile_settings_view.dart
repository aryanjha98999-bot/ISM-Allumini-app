import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/providers.dart';
import '../../core/utils/normalizers.dart';
import '../../data/models/alumni_profile.dart';

class ProfileSettingsView extends ConsumerStatefulWidget {
  const ProfileSettingsView({super.key});

  @override
  ConsumerState<ProfileSettingsView> createState() => _ProfileSettingsViewState();
}

class _ProfileSettingsViewState extends ConsumerState<ProfileSettingsView> {
  bool _isEditing = false;
  bool _saving = false;

  // Edit Controllers
  final _nameController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _altEmailController = TextEditingController();
  final _altPhoneController = TextEditingController();
  final _designationController = TextEditingController();
  final _organisationController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _pincodeController = TextEditingController();
  bool _isRetired = false;
  int? _retirementYear;

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _whatsappController.dispose();
    _altEmailController.dispose();
    _altPhoneController.dispose();
    _designationController.dispose();
    _organisationController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  void _populateControllers(AlumniProfile profile) {
    _nameController.text = profile.fullName;
    _whatsappController.text = profile.whatsappNo ?? profile.contactNo ?? '';
    _altEmailController.text = profile.altEmail ?? '';
    _altPhoneController.text = profile.altPhone ?? '';
    _designationController.text = profile.currentPosition ?? '';
    _organisationController.text = profile.organisation ?? '';
    _addressController.text = profile.addressLine ?? '';
    _cityController.text = profile.city ?? '';
    _stateController.text = profile.state ?? '';
    _pincodeController.text = profile.pincode ?? '';
    _isRetired = profile.isRetired;
    _retirementYear = profile.retirementYear;
  }

  Future<void> _saveProfile(AlumniProfile profile) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final client = ref.read(supabaseClientProvider);
      final altEmailClean = _altEmailController.text.trim();
      final altPhoneClean = _altPhoneController.text.trim();

      final updateMap = <String, dynamic>{
        'full_name': _nameController.text.trim(),
        'whatsapp_no': Normalizers.normalizePhone(_whatsappController.text.trim()),
        'alt_email': altEmailClean.isNotEmpty ? Normalizers.normalizeEmail(altEmailClean) : null,
        'alt_phone': altPhoneClean.isNotEmpty ? Normalizers.normalizePhone(altPhoneClean) : null,
        'current_position': _designationController.text.trim(),
        'organisation': _organisationController.text.trim(),
        'is_retired': _isRetired,
        'retirement_year': _isRetired ? _retirementYear : null,
        'address_line': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _stateController.text.trim(),
        'pincode': _pincodeController.text.trim(),
      };

      await client.from('profiles').update(updateMap).eq('id', profile.id);
      ref.invalidate(alumniProfileProvider);

      if (mounted) {
        setState(() => _isEditing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.success,
            content: Text('Profile updated successfully'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Failed to update profile: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(alumniProfileProvider);
    final currentUser = ref.watch(supabaseClientProvider).auth.currentUser;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: const Text('My Alumnus Profile'),
        actions: [
          profileAsync.when(
            data: (profile) {
              if (profile == null) return const SizedBox.shrink();
              return TextButton.icon(
                icon: Icon(
                  _isEditing ? Icons.close : Icons.edit_note_rounded,
                  color: AppColors.heritageGold,
                  size: 20,
                ),
                label: Text(
                  _isEditing ? 'Cancel' : 'Edit',
                  style: const TextStyle(
                    color: AppColors.heritageGold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () {
                  setState(() {
                    if (!_isEditing) _populateControllers(profile);
                    _isEditing = !_isEditing;
                  });
                },
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (err, st) => const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(alumniProfileProvider);
          try {
            await ref.read(alumniProfileProvider.future);
          } catch (_) {}
        },
        child: profileAsync.when(
          data: (profile) {
            final activeProfile = profile ?? _synthesizeFallback(currentUser);
            if (_isEditing) {
              return _buildEditMode(activeProfile);
            }
            return _buildViewMode(activeProfile);
          },
          loading: () => _buildSkeletonLoading(),
          error: (err, st) => _buildViewMode(_synthesizeFallback(currentUser)),
        ),
      ),
    );
  }

  Widget _buildSkeletonLoading() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.deepNavy.withAlpha(30),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(height: 24, width: 140, color: Colors.grey.shade200),
        const SizedBox(height: 20),
        for (int i = 0; i < 4; i++) ...[
          Container(
            height: 120,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  AlumniProfile _synthesizeFallback(dynamic user) {
    final meta = (user?.userMetadata as Map<String, dynamic>?) ?? {};
    final fullName = meta['full_name'] as String? ?? user?.email?.split('@').first ?? 'Alumnus';
    return AlumniProfile(
      id: user?.id ?? '',
      fullName: fullName,
      email: user?.email ?? '',
      admissionNo: meta['admission_no'] as String?,
      contactNo: meta['contact_no'] as String?,
      whatsappNo: meta['whatsapp_no'] as String?,
      departmentName: meta['department_id'] as String? ?? 'IIT (ISM) Dhanbad',
      batchYear: (meta['batch_year'] is int ? meta['batch_year'] as int : int.tryParse(meta['batch_year']?.toString() ?? '')) ?? 2020,
      currentPosition: meta['current_position'] as String? ?? 'Alumnus',
      organisation: meta['organisation'] as String? ?? 'IIT (ISM) Dhanbad',
      addressLine: meta['address_line'] as String? ?? 'Campus, Dhanbad',
      city: meta['city'] as String? ?? 'Dhanbad',
      state: meta['state'] as String? ?? 'Jharkhand',
      verificationStatus: meta['verification_status'] as String? ?? 'pending',
    );
  }

  // ---------------------------------------------------------------------------
  // READ-ONLY VIEW MODE (Displaying EVERY field in clean grouped cards)
  // ---------------------------------------------------------------------------
  Widget _buildViewMode(AlumniProfile profile) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      children: [
        // 1. IDENTITY CARD
        _buildIdentityCard(profile),
        const SizedBox(height: 16),

        // 2. CONTACT INFORMATION
        _buildContactCard(profile),
        const SizedBox(height: 16),

        // 3. ALUMNI RECORD (Item 4: Renamed from Alma Matters)
        _buildAlumniRecordCard(profile),
        const SizedBox(height: 16),

        // 4. PROFESSIONAL BACKGROUND
        _buildProfessionalCard(profile),
        const SizedBox(height: 16),

        // 5. RESIDENTIAL ADDRESS
        _buildAddressCard(profile),
        const SizedBox(height: 16),

        // 6. ACCOUNT CREDENTIALS & AUDIT
        _buildAccountAuditCard(profile),
        const SizedBox(height: 24),

        // 7. LOGOUT BUTTON (Item 3: Sign out -> Logout with Confirmation)
        OutlinedButton.icon(
          onPressed: () => _showLogoutConfirmation(context, ref),
          icon: const Icon(Icons.logout_rounded, color: AppColors.error),
          label: const Text(
            'Logout',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.error, width: 1.2),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 36),
      ],
    );
  }

  Widget _buildIdentityCard(AlumniProfile profile) {
    Color badgeColor;
    String badgeText;
    IconData badgeIcon;

    if (profile.verificationStatus == 'verified') {
      badgeColor = AppColors.success;
      badgeText = 'Verified Alumnus';
      badgeIcon = Icons.verified_rounded;
    } else if (profile.verificationStatus == 'rejected') {
      badgeColor = AppColors.error;
      badgeText = 'Verification Rejected';
      badgeIcon = Icons.cancel_rounded;
    } else {
      badgeColor = AppColors.warning;
      badgeText = 'Verification Pending';
      badgeIcon = Icons.pending_actions_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100B1F3A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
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
              radius: 42,
              backgroundColor: AppColors.deepNavy,
              backgroundImage: profile.photoUrl != null && profile.photoUrl!.isNotEmpty
                  ? NetworkImage(profile.photoUrl!)
                  : null,
              child: profile.photoUrl == null || profile.photoUrl!.isEmpty
                  ? Text(
                      profile.fullName.isNotEmpty ? profile.fullName[0].toUpperCase() : 'A',
                      style: const TextStyle(
                        fontSize: 34,
                        color: AppColors.softGold,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            profile.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.deepNavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            profile.designationDisplay,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.tint(badgeColor, 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: badgeColor.withAlpha(150), width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, color: badgeColor, size: 16),
                const SizedBox(width: 6),
                Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(AlumniProfile profile) {
    return _ProfileGroupCard(
      title: 'Contact Information',
      icon: Icons.contact_phone_outlined,
      children: [
        _DetailRow(label: 'Primary Email', value: profile.email),
        const _GoldDivider(),
        _DetailRow(
          label: 'Mobile Number (+91)',
          value: profile.contactNo ?? 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(
          label: 'WhatsApp Number',
          value: profile.whatsappNo ?? 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(
          label: 'Alternate Email',
          value: profile.altEmail != null && profile.altEmail!.isNotEmpty
              ? profile.altEmail!
              : 'Not provided',
          badge: profile.altEmail != null && profile.altEmail!.isNotEmpty
              ? (profile.altEmailVerified ? 'Verified' : 'Unverified')
              : null,
          badgeColor: profile.altEmailVerified ? AppColors.success : AppColors.warning,
        ),
        const _GoldDivider(),
        _DetailRow(
          label: 'Alternate Phone',
          value: profile.altPhone != null && profile.altPhone!.isNotEmpty
              ? profile.altPhone!
              : 'Not provided',
        ),
      ],
    );
  }

  Widget _buildAlumniRecordCard(AlumniProfile profile) {
    final admDisplay = (profile.admissionNo != null && profile.admissionNo!.isNotEmpty)
        ? profile.admissionNo!
        : 'Not provided / pending verification';

    String branchDisplay = profile.branchCustom != null && profile.branchCustom!.isNotEmpty
        ? '${profile.branchCustom!} (as entered)'
        : (profile.branchName ?? profile.departmentName ?? 'Not provided');

    if (profile.branchYearsOffered != null && profile.branchYearsOffered!.isNotEmpty) {
      branchDisplay += ' [Offered: ${profile.branchYearsOffered!}]';
    }

    final courseDisplay = profile.courseCustom != null && profile.courseCustom!.isNotEmpty
        ? '${profile.courseCustom!} (Other)'
        : (profile.courseName ?? 'Not specified');

    final batchDisplay = profile.batchYear != null
        ? 'Class of ${profile.batchYear}'
        : 'Not provided';

    return _ProfileGroupCard(
      title: 'Alumni Record',
      icon: Icons.school_outlined,
      children: [
        _DetailRow(label: 'Admission Number', value: admDisplay),
        const _GoldDivider(),
        _DetailRow(label: 'Course / Degree', value: courseDisplay),
        const _GoldDivider(),
        _DetailRow(
          label: 'Branch / Specialisation',
          value: branchDisplay,
          badge: profile.branchReviewStatus == 'pending'
              ? 'Pending Review'
              : (profile.branchReviewStatus == 'approved' ? 'Approved' : null),
          badgeColor: profile.branchReviewStatus == 'approved' ? AppColors.success : AppColors.warning,
        ),
        const _GoldDivider(),
        _DetailRow(label: 'Passout Batch Year', value: batchDisplay),
      ],
    );
  }

  Widget _buildProfessionalCard(AlumniProfile profile) {
    final isRet = profile.isRetired;

    return _ProfileGroupCard(
      title: isRet ? 'Professional Record (Retired)' : 'Current Engagement',
      icon: isRet ? Icons.military_tech_outlined : Icons.work_outline_rounded,
      trailingBadge: isRet ? 'Retired' : null,
      children: [
        _DetailRow(
          label: isRet ? 'Previous Designation' : 'Current Designation',
          value: (profile.currentPosition != null && profile.currentPosition!.isNotEmpty)
              ? profile.currentPosition!
              : 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(
          label: isRet ? 'Previous Organisation' : 'Organisation',
          value: (profile.organisation != null && profile.organisation!.isNotEmpty)
              ? profile.organisation!
              : 'Not provided',
        ),
        if (isRet) ...[
          const _GoldDivider(),
          _DetailRow(
            label: 'Retirement Year',
            value: profile.retirementYear != null ? profile.retirementYear.toString() : 'Not provided',
          ),
        ],
      ],
    );
  }

  Widget _buildAddressCard(AlumniProfile profile) {
    return _ProfileGroupCard(
      title: 'Residential Address',
      icon: Icons.home_work_outlined,
      children: [
        _DetailRow(
          label: 'Address Line',
          value: (profile.addressLine != null && profile.addressLine!.isNotEmpty)
              ? profile.addressLine!
              : 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(
          label: 'City',
          value: (profile.city != null && profile.city!.isNotEmpty) ? profile.city! : 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(
          label: 'State',
          value: (profile.state != null && profile.state!.isNotEmpty) ? profile.state! : 'Not provided',
        ),
        const _GoldDivider(),
        _DetailRow(label: 'Country', value: profile.country),
        const _GoldDivider(),
        _DetailRow(
          label: 'PIN / Postal Code',
          value: (profile.pincode != null && profile.pincode!.isNotEmpty) ? profile.pincode! : 'Not provided',
        ),
      ],
    );
  }

  Widget _buildAccountAuditCard(AlumniProfile profile) {
    final memberSince = profile.createdAt != null
        ? '${profile.createdAt!.day} ${_month(profile.createdAt!.month)} ${profile.createdAt!.year}'
        : 'Registered Alumnus';

    final consentDate = profile.consentAt != null
        ? '${profile.consentAt!.day} ${_month(profile.consentAt!.month)} ${profile.consentAt!.year}'
        : (profile.createdAt != null
            ? '${profile.createdAt!.day} ${_month(profile.createdAt!.month)} ${profile.createdAt!.year}'
            : 'Acknowledged');

    return _ProfileGroupCard(
      title: 'Account & Membership',
      icon: Icons.shield_outlined,
      children: [
        _DetailRow(label: 'Member Since', value: memberSince),
        const _GoldDivider(),
        _DetailRow(label: 'Consent Date (Terms & Policy)', value: consentDate),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // EDIT MODE (Reuses same validation as registration)
  // ---------------------------------------------------------------------------
  Widget _buildEditMode(AlumniProfile profile) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.tint(AppColors.heritageGold, 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.heritageGold),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.deepNavy, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'You are in Edit Mode. Tap Save Changes when finished.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Name
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Full Name *'),
            validator: (v) => (v == null || v.trim().length < 2) ? 'Please enter your full name' : null,
          ),
          const SizedBox(height: 14),

          // WhatsApp
          TextFormField(
            controller: _whatsappController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'WhatsApp Mobile Number',
              hintText: 'e.g. +91 9876543210',
            ),
          ),
          const SizedBox(height: 14),

          // Alt Email
          TextFormField(
            controller: _altEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Alternate Email Address',
              hintText: 'e.g. personal@gmail.com',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final email = v.trim().toLowerCase();
              if (email == profile.email.toLowerCase()) {
                return 'Alternate email cannot be same as primary email';
              }
              if (!email.contains('@') || !email.contains('.')) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Alt Phone
          TextFormField(
            controller: _altPhoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Alternate Mobile Number',
              hintText: 'e.g. +91 9876543210',
            ),
          ),
          const SizedBox(height: 14),

          // Retired Checkbox
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('I am retired', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Toggle to record former designation and retirement year', style: TextStyle(fontSize: 12)),
            value: _isRetired,
            onChanged: (v) => setState(() => _isRetired = v ?? false),
          ),
          const SizedBox(height: 10),

          // Designation
          TextFormField(
            controller: _designationController,
            decoration: InputDecoration(
              labelText: _isRetired ? 'Previous Designation' : 'Current Designation',
            ),
          ),
          const SizedBox(height: 14),

          // Organisation
          TextFormField(
            controller: _organisationController,
            decoration: InputDecoration(
              labelText: _isRetired ? 'Previous Organisation' : 'Current Organisation',
            ),
          ),
          const SizedBox(height: 14),

          // Retirement Year (if retired)
          if (_isRetired) ...[
            DropdownButtonFormField<int>(
              initialValue: _retirementYear ?? DateTime.now().year,
              decoration: const InputDecoration(labelText: 'Retirement Year'),
              items: [
                for (int y = DateTime.now().year; y >= 1950; y--)
                  DropdownMenuItem(value: y, child: Text(y.toString())),
              ],
              onChanged: (y) => setState(() => _retirementYear = y),
            ),
            const SizedBox(height: 14),
          ],

          // Address Line
          TextFormField(
            controller: _addressController,
            decoration: const InputDecoration(labelText: 'Address Line'),
          ),
          const SizedBox(height: 14),

          // City & State
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _cityController,
                  decoration: const InputDecoration(labelText: 'City'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _stateController,
                  decoration: const InputDecoration(labelText: 'State'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // PIN Code
          TextFormField(
            controller: _pincodeController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'PIN / Postal Code'),
          ),
          const SizedBox(height: 24),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => setState(() => _isEditing = false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.deepNavy),
                  onPressed: _saving ? null : () => _saveProfile(profile),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save Changes'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 36),
        ],
      ),
    );
  }

  static String _month(int m) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return (m >= 1 && m <= 12) ? months[m - 1] : '';
  }
}

// ---------------------------------------------------------------------------
// HELPER COMPONENTS (Card Grouping, Gold Dividers, Detail Row)
// ---------------------------------------------------------------------------
class _ProfileGroupCard extends StatelessWidget {
  const _ProfileGroupCard({
    required this.title,
    required this.icon,
    required this.children,
    this.trailingBadge,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? trailingBadge;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C0B1F3A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Icon(icon, color: AppColors.heritageGold, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepNavy,
                    letterSpacing: 0.1,
                  ),
                ),
                if (trailingBadge != null) ...[
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.tint(AppColors.heritageGold, 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.heritageGold),
                    ),
                    child: Text(
                      trailingBadge!,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.deepNavy,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.badge,
    this.badgeColor,
  });

  final String label;
  final String value;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.tint(badgeColor ?? AppColors.heritageGold, 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: badgeColor ?? AppColors.heritageGold),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: badgeColor ?? AppColors.heritageGold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoldDivider extends StatelessWidget {
  const _GoldDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Divider(
        height: 1,
        color: AppColors.heritageGold.withAlpha(50),
        thickness: 0.8,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ITEM 3: CONFIRMATION LOGOUT DIALOG
// ---------------------------------------------------------------------------
void _showLogoutConfirmation(BuildContext context, WidgetRef ref) {
  bool isLoggingOut = false;

  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cancel',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (ctx, anim1, anim2) {
      return StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 310,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.ivory,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.heritageGold.withAlpha(120), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x330B1F3A), blurRadius: 20, offset: Offset(0, 8)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.tint(AppColors.heritageGold, 0.15),
                      ),
                      child: const Icon(Icons.logout_rounded, color: AppColors.heritageGold, size: 28),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Logout?',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Are you sure you want to logout?',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: AppColors.ink),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.deepNavy),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: isLoggingOut ? null : () => Navigator.pop(dialogCtx),
                            child: const Text('Cancel', style: TextStyle(color: AppColors.deepNavy, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.deepNavy,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: isLoggingOut
                                ? null
                                : () async {
                                    setDialogState(() => isLoggingOut = true);
                                    try {
                                      await ref.read(authRepoProvider).signOut();
                                      ref.invalidate(alumniProfileProvider);
                                      if (ctx.mounted) Navigator.pop(dialogCtx);
                                      if (context.mounted) {
                                        context.go('/login');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            backgroundColor: AppColors.deepNavy,
                                            content: Text('You have been logged out'),
                                          ),
                                        );
                                      }
                                    } catch (_) {
                                      setDialogState(() => isLoggingOut = false);
                                    }
                                  },
                            child: isLoggingOut
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('Logout', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: curved, child: child),
      );
    },
  );
}
