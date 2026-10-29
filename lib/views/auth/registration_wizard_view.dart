import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/models/alumni_profile.dart';
import '../../data/repositories/alumni_auth_repository.dart';

class RegistrationWizardView extends ConsumerStatefulWidget {
  const RegistrationWizardView({super.key});

  @override
  ConsumerState<RegistrationWizardView> createState() =>
      _RegistrationWizardViewState();
}

class _RegistrationWizardViewState
    extends ConsumerState<RegistrationWizardView> {
  int _step = 1;
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();

  // Step 1 Controllers
  final _nameController = TextEditingController();
  final _admissionNoController = TextEditingController();
  final _contactController = TextEditingController();
  final _whatsappController = TextEditingController();
  bool _sameAsContact = true;
  bool _dontRememberAdmission = false;

  // Step 2 Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _selectedDepartmentId;
  int _selectedBatchYear = 2020;
  final _designationController = TextEditingController();
  final _organisationController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _pincodeController = TextEditingController();
  bool _consentChecked = false;
  bool _loading = false;

  // Live availability states
  Timer? _emailDebounce;
  bool _emailChecking = false;
  bool _emailAvailable = false;
  String? _emailError;

  Timer? _phoneDebounce;
  bool _phoneChecking = false;
  bool _phoneAvailable = false;
  String? _phoneError;
  String? _phoneMaskedEmail;

  Timer? _admissionDebounce;
  bool _admissionChecking = false;
  bool _admissionAvailable = false;
  String? _admissionError;
  String? _claimedProfileId;

  @override
  void initState() {
    super.initState();
    _contactController.addListener(_onContactChanged);
    _admissionNoController.addListener(_onAdmissionChanged);
    _emailController.addListener(_onEmailChanged);
  }

  @override
  void dispose() {
    _emailDebounce?.cancel();
    _phoneDebounce?.cancel();
    _admissionDebounce?.cancel();
    _nameController.dispose();
    _admissionNoController.dispose();
    _contactController.dispose();
    _whatsappController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _designationController.dispose();
    _organisationController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  void _onSameAsContactChanged(bool? val) {
    setState(() {
      _sameAsContact = val ?? false;
      if (_sameAsContact) {
        _whatsappController.text = _contactController.text;
      }
    });
  }

  void _onContactChanged() {
    final text = _contactController.text.trim();
    if (_sameAsContact) {
      _whatsappController.text = text;
    }
    _phoneDebounce?.cancel();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      setState(() {
        _phoneChecking = false;
        _phoneAvailable = false;
        _phoneError = null;
        _phoneMaskedEmail = null;
      });
      return;
    }

    _phoneDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _phoneChecking = true;
        _phoneError = null;
      });
      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(phone: text);
        if (!mounted) return;
        if (res['available'] == false && res['code'] == 'PHONE_EXISTS') {
          setState(() {
            _phoneChecking = false;
            _phoneAvailable = false;
            _phoneError = res['message']?.toString();
            _phoneMaskedEmail = res['hint'] is Map
                ? res['hint']['maskedEmail']?.toString()
                : null;
          });
        } else {
          setState(() {
            _phoneChecking = false;
            _phoneAvailable = true;
            _phoneError = null;
            _phoneMaskedEmail = null;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _phoneChecking = false);
      }
    });
  }

  void _onAdmissionChanged() {
    final text = _admissionNoController.text.trim();
    _admissionDebounce?.cancel();
    if (text.isEmpty || _dontRememberAdmission) {
      setState(() {
        _admissionChecking = false;
        _admissionAvailable = false;
        _admissionError = null;
        _claimedProfileId = null;
      });
      return;
    }

    _admissionDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _admissionChecking = true;
        _admissionError = null;
      });
      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(admissionNo: text);
        if (!mounted) return;
        if (res['available'] == false &&
            res['code'] == 'ADMISSION_NO_CLAIMED') {
          setState(() {
            _admissionChecking = false;
            _admissionAvailable = false;
            _admissionError = res['message']?.toString();
            _claimedProfileId = res['existing_profile_id']?.toString();
          });
        } else {
          setState(() {
            _admissionChecking = false;
            _admissionAvailable = true;
            _admissionError = null;
            _claimedProfileId = null;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _admissionChecking = false);
      }
    });
  }

  void _onEmailChanged() {
    final text = _emailController.text.trim();
    _emailDebounce?.cancel();
    if (!text.contains('@') || text.length < 5) {
      setState(() {
        _emailChecking = false;
        _emailAvailable = false;
        _emailError = null;
      });
      return;
    }

    _emailDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _emailChecking = true;
        _emailError = null;
      });
      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(email: text);
        if (!mounted) return;
        if (res['available'] == false && res['code'] == 'EMAIL_EXISTS') {
          setState(() {
            _emailChecking = false;
            _emailAvailable = false;
            _emailError = res['message']?.toString();
          });
        } else {
          setState(() {
            _emailChecking = false;
            _emailAvailable = true;
            _emailError = null;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _emailChecking = false);
      }
    });
  }

  void _openClaimDialog() {
    final notesController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: AppColors.heritageGold),
            SizedBox(width: 8),
            Text('Admission Number Claim'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Admission number ${_admissionNoController.text.trim()} is currently registered. Submit a claim to the Alumni Cell to verify your ownership.',
              style: const TextStyle(fontSize: 13, color: AppColors.ink),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Additional verification details (optional)',
                hintText:
                    'e.g. your original degree name, passout year, or college ID details',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                final repo = ref.read(authRepoProvider);
                await repo.submitAlumniClaim(
                  admissionNo: _admissionNoController.text.trim(),
                  existingProfileId: _claimedProfileId ?? '',
                  claimantDetails: {
                    'claimant_name': _nameController.text.trim(),
                    'claimant_contact': _contactController.text.trim(),
                    'claimant_email': _emailController.text.trim(),
                    'notes': notesController.text.trim(),
                  },
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text(
                        'Verification claim submitted to Admin. The Alumni Cell will review your application.',
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.error,
                      content: Text('Failed to submit claim: $e'),
                    ),
                  );
                }
              }
            },
            child: const Text('Submit Claim'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitRegistration() async {
    if (!_step2Key.currentState!.validate()) return;
    if (!_consentChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the Terms & Privacy Policy to proceed.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final repo = ref.read(authRepoProvider);
      final res = await repo.registerAlumni(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
        admissionNo: _dontRememberAdmission
            ? null
            : _admissionNoController.text,
        contactNo: _contactController.text,
        whatsappNo: _sameAsContact
            ? _contactController.text
            : _whatsappController.text,
        departmentId: _selectedDepartmentId,
        batchYear: _selectedBatchYear,
        currentPosition: _designationController.text,
        organisation: _organisationController.text,
        addressLine: _addressController.text,
        city: _cityController.text,
        state: _stateController.text,
        pincode: _pincodeController.text,
      );

      final status = res['verificationStatus'] ?? res['status'] ?? 'pending';
      final flagged = res['flagged'] == true;

      if (mounted) {
        _showConfirmationDialog(status, flagged: flagged);
      }
    } on RegistrationException catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_EXISTS') {
        setState(() => _emailError = e.message);
      } else if (e.code == 'PHONE_EXISTS') {
        setState(() {
          _step = 1;
          _phoneError = e.message;
          _phoneMaskedEmail = e.hint?['maskedEmail']?.toString();
        });
      } else if (e.code == 'ADMISSION_NO_CLAIMED') {
        setState(() {
          _step = 1;
          _admissionError = e.message;
          _claimedProfileId = e.existingProfileId;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(e.message),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showConfirmationDialog(String status, {bool flagged = false}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.celebration, color: AppColors.heritageGold),
            SizedBox(width: 10),
            Text('Welcome Home!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              flagged
                  ? 'Your registration is under review.'
                  : 'Your alumnus profile has been submitted successfully to IIT (ISM) Dhanbad.',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.tint(
                  status == 'verified' ? AppColors.success : AppColors.warning,
                  0.1,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                flagged
                    ? 'Status: Verification in progress (under cell review).'
                    : (status == 'verified'
                        ? 'Status: Verified automatically against institute records.'
                        : 'Status: Pending Verification by the Alumni Cell.'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: status == 'verified'
                      ? AppColors.success
                      : AppColors.warning,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'You can now sign in with your email and password to view circulars and track your onboarding.',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/login');
            },
            child: const Text('Proceed to Sign In'),
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentDropdown(List<Department> depts) {
    final validDepts = depts.isNotEmpty
        ? depts
        : AlumniAuthRepository.officialDepartments;
    return DropdownButtonFormField<String>(
      initialValue: _selectedDepartmentId,
      decoration: const InputDecoration(
        labelText: 'Department *',
        prefixIcon: Icon(Icons.school, color: AppColors.heritageGold, size: 20),
      ),
      isExpanded: true,
      items: validDepts
          .map(
            (d) => DropdownMenuItem(
              value: d.id,
              child: Text(
                d.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          )
          .toList(),
      onChanged: (v) => setState(() => _selectedDepartmentId = v),
      validator: (v) => v == null ? 'Please select your department' : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final deptsAsync = ref.watch(departmentsProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_step == 2) {
          setState(() => _step = 1);
        } else {
          context.go('/login');
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('Alumnus Registration'),
          backgroundColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (_step == 2) {
                setState(() => _step = 1);
              } else {
                context.go('/login');
              }
            },
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  children: [
                    const BrandCrestHeader(logoSize: 76),
                    const SizedBox(height: 20),

                    // Stepper Progress
                    Row(
                      children: [
                        _StepBadge(
                          step: 1,
                          current: _step,
                          title: 'Core Details',
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            color: _step > 1
                                ? AppColors.heritageGold
                                : AppColors.line,
                          ),
                        ),
                        _StepBadge(
                          step: 2,
                          current: _step,
                          title: 'Heritage & Career',
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    if (_step == 1) ...[
                      Form(
                        key: _step1Key,
                        child: SectionCard(
                          title: 'Step 1: Core Information',
                          subtitle: 'Primary contact & identification details',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name *',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                    ? 'Name is required'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              if (!_dontRememberAdmission) ...[
                                TextFormField(
                                  controller: _admissionNoController,
                                  decoration: InputDecoration(
                                    labelText:
                                        'Admission Number (e.g. 19JE0001) *',
                                    suffixIcon: _admissionChecking
                                        ? const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            ),
                                          )
                                        : (_admissionAvailable
                                            ? const Icon(Icons.check_circle,
                                                color: AppColors.success)
                                            : (_admissionError != null
                                                ? const Icon(Icons.error,
                                                    color: AppColors.error)
                                                : null)),
                                  ),
                                  validator: (v) {
                                    if (_dontRememberAdmission) return null;
                                    return (v == null || v.trim().isEmpty)
                                        ? 'Admission No is required'
                                        : null;
                                  },
                                ),
                                if (_admissionError != null) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.tint(
                                          AppColors.warning, 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: AppColors.warning
                                              .withAlpha(120)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _admissionError!,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                minimumSize: const Size(0, 32),
                                              ),
                                              onPressed: () => setState(() =>
                                                  _admissionNoController
                                                      .clear()),
                                              child: const Text('Fix Number',
                                                  style:
                                                      TextStyle(fontSize: 12)),
                                            ),
                                            const SizedBox(width: 8),
                                            FilledButton.tonal(
                                              style: FilledButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                minimumSize: const Size(0, 32),
                                              ),
                                              onPressed: _openClaimDialog,
                                              child: const Text(
                                                  'Request Verification',
                                                  style:
                                                      TextStyle(fontSize: 12)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                              Material(
                                color: Colors.transparent,
                                child: CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    "I don't remember my admission number",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    "Older alumni can leave this blank; verification will be routed to the Alumni Cell manually.",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  value: _dontRememberAdmission,
                                  onChanged: (v) => setState(() {
                                    _dontRememberAdmission = v ?? false;
                                    if (_dontRememberAdmission) {
                                      _admissionError = null;
                                      _admissionAvailable = false;
                                    }
                                  }),
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _contactController,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  labelText: 'Contact Mobile (+91) *',
                                  suffixIcon: _phoneChecking
                                      ? const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                        )
                                      : (_phoneAvailable
                                          ? const Icon(Icons.check_circle,
                                              color: AppColors.success)
                                          : (_phoneError != null
                                              ? const Icon(Icons.error,
                                                  color: AppColors.error)
                                              : null)),
                                ),
                                validator: (v) => (v == null || v.length < 10)
                                    ? 'Enter valid 10-digit number'
                                    : null,
                              ),
                              if (_phoneError != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.tint(AppColors.error, 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: AppColors.error.withAlpha(120)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _phoneMaskedEmail != null
                                            ? 'Mobile already linked to account ($_phoneMaskedEmail).'
                                            : _phoneError!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.error,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          FilledButton.tonal(
                                            style: FilledButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              minimumSize: const Size(0, 32),
                                            ),
                                            onPressed: () =>
                                                context.go('/login'),
                                            child: const Text('Log In',
                                                style:
                                                    TextStyle(fontSize: 12)),
                                          ),
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              minimumSize: const Size(0, 32),
                                            ),
                                            onPressed: () => setState(() =>
                                                _contactController.clear()),
                                            child: const Text(
                                                'Use Different Number',
                                                style:
                                                    TextStyle(fontSize: 12)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Material(
                                color: Colors.transparent,
                                child: CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'WhatsApp number same as contact mobile',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                  value: _sameAsContact,
                                  onChanged: _onSameAsContactChanged,
                                ),
                              ),
                              if (!_sameAsContact) ...[
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _whatsappController,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'WhatsApp Mobile *',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: () {
                                    if (_phoneError != null) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          backgroundColor: AppColors.error,
                                          content: Text(_phoneError!),
                                        ),
                                      );
                                      return;
                                    }
                                    if (_step1Key.currentState!.validate()) {
                                      setState(() => _step = 2);
                                    }
                                  },
                                  child: const Text('Continue to Step 2'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      Form(
                        key: _step2Key,
                        child: SectionCard(
                          title: 'Step 2: Heritage & Career',
                          subtitle:
                              'Help the alumni network locate your cohort',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                decoration: InputDecoration(
                                  labelText: 'Email Address *',
                                  suffixIcon: _emailChecking
                                      ? const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                        )
                                      : (_emailAvailable
                                          ? const Icon(Icons.check_circle,
                                              color: AppColors.success)
                                          : (_emailError != null
                                              ? const Icon(Icons.error,
                                                  color: AppColors.error)
                                              : null)),
                                ),
                                validator: (v) =>
                                    (v == null || !v.contains('@'))
                                    ? 'Enter a valid email'
                                    : null,
                              ),
                              if (_emailError != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.tint(AppColors.error, 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: AppColors.error.withAlpha(120)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _emailError!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.error,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          FilledButton.tonal(
                                            style: FilledButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              minimumSize: const Size(0, 32),
                                            ),
                                            onPressed: () =>
                                                context.go('/login'),
                                            child: const Text('Log In',
                                                style:
                                                    TextStyle(fontSize: 12)),
                                          ),
                                          const SizedBox(width: 8),
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              minimumSize: const Size(0, 32),
                                            ),
                                            onPressed: () async {
                                              final sm = ScaffoldMessenger.of(context);
                                              try {
                                                await ref
                                                    .read(authRepoProvider)
                                                    .resetPassword(
                                                        _emailController.text);
                                                sm.showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                        'Password reset link sent to your email.'),
                                                  ),
                                                );
                                              } catch (e) {
                                                sm.showSnackBar(
                                                  SnackBar(
                                                      content:
                                                          Text('Error: $e')),
                                                );
                                              }
                                            },
                                            child: const Text('Forgot Password',
                                                style:
                                                    TextStyle(fontSize: 12)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: 'Create Password *',
                                ),
                                validator: (v) => (v == null || v.length < 6)
                                    ? 'At least 6 characters'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              deptsAsync.when(
                                data: (depts) =>
                                    _buildDepartmentDropdown(depts),
                                loading: () => _buildDepartmentDropdown(
                                  AlumniAuthRepository.officialDepartments,
                                ),
                                error: (e, st) => _buildDepartmentDropdown(
                                  AlumniAuthRepository.officialDepartments,
                                ),
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                initialValue: _selectedBatchYear,
                                decoration: const InputDecoration(
                                  labelText: 'Passout / Batch Year *',
                                ),
                                items: List.generate(101, (i) {
                                  final year = 2026 - i;
                                  return DropdownMenuItem(
                                    value: year,
                                    child: Text('$year'),
                                  );
                                }),
                                onChanged: (v) => setState(
                                  () => _selectedBatchYear = v ?? 2020,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _designationController,
                                decoration: const InputDecoration(
                                  labelText: 'Current Designation',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _organisationController,
                                decoration: const InputDecoration(
                                  labelText: 'Company / Organisation',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _addressController,
                                decoration: const InputDecoration(
                                  labelText: 'Residential Address',
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _cityController,
                                      decoration: const InputDecoration(
                                        labelText: 'City',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _stateController,
                                      decoration: const InputDecoration(
                                        labelText: 'State',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _pincodeController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'PIN Code',
                                ),
                              ),
                              const SizedBox(height: 14),
                              Material(
                                color: Colors.transparent,
                                child: CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'I consent to IIT (ISM) Dhanbad processing my alumni data in accordance with the institute Privacy Policy.',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  value: _consentChecked,
                                  onChanged: (v) => setState(
                                    () => _consentChecked = v ?? false,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  OutlinedButton(
                                    onPressed: () => setState(() => _step = 1),
                                    child: const Text('Back'),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: _loading
                                          ? null
                                          : _submitRegistration,
                                      child: _loading
                                          ? const SizedBox(
                                              height: 18,
                                              width: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text('Submit Registration'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({
    required this.step,
    required this.current,
    required this.title,
  });
  final int step;
  final int current;
  final String title;

  @override
  Widget build(BuildContext context) {
    final active = current >= step;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: active ? AppColors.deepNavy : AppColors.line,
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? AppColors.heritageGold : AppColors.line,
            ),
          ),
          child: Center(
            child: Text(
              '$step',
              style: TextStyle(
                color: active ? Colors.white : AppColors.muted,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.deepNavy : AppColors.muted,
          ),
        ),
      ],
    );
  }
}
