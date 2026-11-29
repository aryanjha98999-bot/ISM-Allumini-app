import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/normalizers.dart';
import '../../core/widgets/common.dart';
import '../../data/models/alumni_profile.dart';
import '../../data/repositories/alumni_auth_repository.dart';

/// 7 Discrete States for Admission Number validation indicator (Bug 3)
enum AdmissionStatus {
  empty, // 1. Empty: no icon
  typing, // 2. Typing / debounce (500ms): subtle waiting icon
  checking, // 3. Checking spinner: CircularProgressIndicator
  valid, // 4. Valid format ✓: Icons.check_circle, green AppColors.success
  invalid, // 5. Invalid format ✗: Icons.cancel, red AppColors.error
  claimed, // 6. Already registered ⚠: Icons.warning_amber_rounded, amber AppColors.warning
  networkError, // 7. Network error !: Icons.sync_problem, retry button
}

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

  // Step 1: Core Identification
  final _nameController = TextEditingController();
  final _admissionNoController = TextEditingController();
  final _contactController = TextEditingController();
  final _whatsappController = TextEditingController();
  bool _sameAsContact = true;
  bool _dontRememberAdmission = false;

  // Step 2: Academic & Professional Credentials
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _altEmailController = TextEditingController();
  final _altPhoneController = TextEditingController();

  CourseItem? _selectedCourse;
  BranchItem? _selectedBranch;
  bool _isCustomBranch = false;
  final _customCourseController = TextEditingController();
  final _customBranchController = TextEditingController();
  final _customYearsOfferedController = TextEditingController();

  late int _selectedBatchYear;
  bool _isRetired = false;
  int? _selectedRetirementYear;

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

  Timer? _altEmailDebounce;
  bool _altEmailChecking = false;
  bool _altEmailAvailable = false;
  String? _altEmailError;

  Timer? _phoneDebounce;
  bool _phoneChecking = false;
  bool _phoneAvailable = false;
  String? _phoneError;
  String? _phoneMaskedEmail;

  Timer? _altPhoneDebounce;
  bool _altPhoneChecking = false;
  bool _altPhoneAvailable = false;
  String? _altPhoneError;

  // Admission Number state machine (Bug 3)
  Timer? _admissionDebounce;
  int _admissionSeq = 0;
  AdmissionStatus _admissionStatus = AdmissionStatus.empty;
  String? _admissionError;
  String? _claimedProfileId;

  @override
  void initState() {
    super.initState();
    _selectedBatchYear = DateTime.now().year;
    _contactController.addListener(_onContactChanged);
    _admissionNoController.addListener(_onAdmissionChanged);
    _emailController.addListener(_onEmailChanged);
    _altEmailController.addListener(_onAltEmailChanged);
    _altPhoneController.addListener(_onAltPhoneChanged);
  }

  @override
  void dispose() {
    _emailDebounce?.cancel();
    _altEmailDebounce?.cancel();
    _phoneDebounce?.cancel();
    _altPhoneDebounce?.cancel();
    _admissionDebounce?.cancel();

    _nameController.dispose();
    _admissionNoController.dispose();
    _contactController.dispose();
    _whatsappController.dispose();

    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _altEmailController.dispose();
    _altPhoneController.dispose();

    _customCourseController.dispose();
    _customBranchController.dispose();
    _customYearsOfferedController.dispose();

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

  void _onAltPhoneChanged() {
    final text = _altPhoneController.text.trim();
    _altPhoneDebounce?.cancel();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      setState(() {
        _altPhoneChecking = false;
        _altPhoneAvailable = false;
        _altPhoneError = null;
      });
      return;
    }

    _altPhoneDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _altPhoneChecking = true;
        _altPhoneError = null;
      });
      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(altPhone: text);
        if (!mounted) return;
        if (res['available'] == false && res['code'] == 'ALT_PHONE_EXISTS') {
          setState(() {
            _altPhoneChecking = false;
            _altPhoneAvailable = false;
            _altPhoneError = res['message']?.toString();
          });
        } else {
          setState(() {
            _altPhoneChecking = false;
            _altPhoneAvailable = true;
            _altPhoneError = null;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _altPhoneChecking = false);
      }
    });
  }

  /// 7-state admission number checking with cancellation token & lenient format (Bug 3)
  void _onAdmissionChanged() {
    final text = _admissionNoController.text.trim();
    _admissionDebounce?.cancel();
    _admissionSeq++;
    final seq = _admissionSeq;

    if (text.isEmpty || _dontRememberAdmission) {
      setState(() {
        _admissionStatus = AdmissionStatus.empty;
        _admissionError = null;
        _claimedProfileId = null;
      });
      return;
    }

    setState(() {
      _admissionStatus = AdmissionStatus.typing;
      _admissionError = null;
    });

    _admissionDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted || seq != _admissionSeq) return;

      // 1. If illegal characters are entered, flag immediately
      if (!RegExp(r'^[A-Za-z0-9/-]+$').hasMatch(text)) {
        setState(() {
          _admissionStatus = AdmissionStatus.invalid;
          _admissionError = 'Only letters, numbers, "/", and "-" are allowed';
        });
        return;
      }

      // 2. While user has typed fewer than 4 characters, they are still typing!
      // Do not show length error banner prematurely.
      if (text.length < 4) {
        setState(() {
          _admissionStatus = AdmissionStatus.typing;
          _admissionError = null;
        });
        return;
      }

      // 3. Max length check
      if (text.length > 20) {
        setState(() {
          _admissionStatus = AdmissionStatus.invalid;
          _admissionError = 'Maximum 20 characters allowed';
        });
        return;
      }

      setState(() {
        _admissionStatus = AdmissionStatus.checking;
        _admissionError = null;
      });

      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(admissionNo: text);
        if (!mounted || seq != _admissionSeq) return;

        if (res['available'] == false &&
            res['code'] == 'ADMISSION_NO_CLAIMED') {
          setState(() {
            _admissionStatus = AdmissionStatus.claimed;
            _admissionError = res['message']?.toString() ??
                'This admission number is already registered.';
            _claimedProfileId = res['existing_profile_id']?.toString();
          });
        } else {
          setState(() {
            _admissionStatus = AdmissionStatus.valid;
            _admissionError = null;
            _claimedProfileId = null;
          });
        }
      } catch (_) {
        if (!mounted || seq != _admissionSeq) return;
        setState(() {
          _admissionStatus = AdmissionStatus.networkError;
          _admissionError =
              'Network error checking availability. Tap icon to retry.';
        });
      }
    });
  }

  Widget? _buildAdmissionSuffixIcon() {
    switch (_admissionStatus) {
      case AdmissionStatus.empty:
        return null;
      case AdmissionStatus.typing:
        return const Tooltip(
          message: 'Typing...',
          child: Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
              width: 16,
              height: 16,
              child: Icon(Icons.edit_outlined, size: 16, color: AppColors.muted),
            ),
          ),
        );
      case AdmissionStatus.checking:
        return const Padding(
          padding: EdgeInsets.all(12),
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.heritageGold,
            ),
          ),
        );
      case AdmissionStatus.valid:
        return const Tooltip(
          message: 'Admission number format valid & available',
          child: Icon(Icons.check_circle, color: AppColors.success),
        );
      case AdmissionStatus.invalid:
        return const Tooltip(
          message: 'Invalid admission number format',
          child: Icon(Icons.cancel, color: AppColors.error),
        );
      case AdmissionStatus.claimed:
        return const Tooltip(
          message: 'Admission number already registered',
          child: Icon(Icons.warning_amber_rounded, color: AppColors.warning),
        );
      case AdmissionStatus.networkError:
        return IconButton(
          tooltip: 'Retry checking availability',
          icon: const Icon(Icons.sync_problem, color: AppColors.warning),
          onPressed: _onAdmissionChanged,
        );
    }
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

  void _onAltEmailChanged() {
    final text = _altEmailController.text.trim();
    _altEmailDebounce?.cancel();
    if (!text.contains('@') || text.length < 5) {
      setState(() {
        _altEmailChecking = false;
        _altEmailAvailable = false;
        _altEmailError = null;
      });
      return;
    }

    _altEmailDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() {
        _altEmailChecking = true;
        _altEmailError = null;
      });
      try {
        final repo = ref.read(authRepoProvider);
        final res = await repo.checkAvailability(altEmail: text);
        if (!mounted) return;
        if (res['available'] == false && res['code'] == 'ALT_EMAIL_EXISTS') {
          setState(() {
            _altEmailChecking = false;
            _altEmailAvailable = false;
            _altEmailError = res['message']?.toString();
          });
        } else {
          setState(() {
            _altEmailChecking = false;
            _altEmailAvailable = true;
            _altEmailError = null;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _altEmailChecking = false);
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
                    'e.g. original degree name, passout year, or college ID details',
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
      final isOtherCourse = _selectedCourse?.code == 'OTHER';

      final res = await repo.registerAlumni(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _nameController.text.trim(),
        admissionNo: _dontRememberAdmission
            ? null
            : _admissionNoController.text.trim(),
        contactNo: _contactController.text.trim(),
        whatsappNo: _sameAsContact
            ? _contactController.text.trim()
            : _whatsappController.text.trim(),
        courseId: _selectedCourse?.id,
        branchId: _isCustomBranch ? null : _selectedBranch?.id,
        courseCustom: isOtherCourse ? _customCourseController.text.trim() : null,
        branchCustom: (_isCustomBranch || isOtherCourse)
            ? _customBranchController.text.trim()
            : null,
        branchYearsOffered: (_isCustomBranch || isOtherCourse)
            ? _customYearsOfferedController.text.trim()
            : null,
        altEmail: _altEmailController.text.trim().isNotEmpty
            ? _altEmailController.text.trim()
            : null,
        altPhone: _altPhoneController.text.trim().isNotEmpty
            ? _altPhoneController.text.trim()
            : null,
        isRetired: _isRetired,
        retirementYear: _isRetired ? _selectedRetirementYear : null,
        batchYear: _selectedBatchYear,
        currentPosition: _designationController.text.trim(),
        organisation: _organisationController.text.trim(),
        addressLine: _addressController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        pincode: _pincodeController.text.trim(),
      );

      // Auto-sign in if session is not yet active
      try {
        if (ref.read(authRepoProvider).currentUser == null) {
          await repo.signInWithPassword(
            _emailController.text.trim(),
            _passwordController.text,
          );
        }
      } catch (loginErr) {
        debugPrint('Auto login post registration note: $loginErr');
      }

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
      } else if (e.code == 'ALT_EMAIL_EXISTS') {
        setState(() => _altEmailError = e.message);
      } else if (e.code == 'ALT_PHONE_EXISTS') {
        setState(() => _altPhoneError = e.message);
      } else {
        final isUnavailable = e.code == 'UNAVAILABLE' ||
            e.code == 'NOT_FOUND' ||
            e.message.toLowerCase().contains('not found') ||
            e.message.toLowerCase().contains('temporarily') ||
            e.message.toLowerCase().contains('failed host lookup');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              isUnavailable
                  ? 'Service temporarily unavailable. Please try again later.'
                  : e.message,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Service temporarily unavailable. Please try again later.'),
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
        title: const Row(
          children: [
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
              'Your profile is registered! Tap below to open your Centenary alumni dashboard.',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/login');
            },
            child: const Text('Go to Login'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.deepNavy),
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/home');
            },
            child: const Text('Go to Dashboard'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(coursesProvider);
    final branchesAsync = _selectedCourse != null
        ? ref.watch(branchesProvider(_selectedCourse!.id))
        : null;

    final currentYear = DateTime.now().year;

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: const Text('Alumnus Registration'),
        backgroundColor: AppColors.deepNavy,
        foregroundColor: Colors.white,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                children: [
                  // Step Indicator Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _StepBadge(
                        step: 1,
                        current: _step,
                        title: 'Identification',
                      ),
                      Container(
                        width: 36,
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: _step >= 2
                            ? AppColors.heritageGold
                            : AppColors.line,
                      ),
                      _StepBadge(
                        step: 2,
                        current: _step,
                        title: 'Academic & Career',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // STEP 1: Identification
                  if (_step == 1) ...[
                    Form(
                      key: _step1Key,
                      child: SectionCard(
                        title: 'Step 1: Core Information',
                        subtitle: 'Primary contact & verification records',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Full Name *',
                                hintText:
                                    'Enter your full name as per institute records',
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Name is required'
                                      : null,
                            ),
                            const SizedBox(height: 14),

                            // Admission Number with 7 discrete states (Bug 3)
                            if (!_dontRememberAdmission) ...[
                              TextFormField(
                                controller: _admissionNoController,
                                decoration: InputDecoration(
                                  labelText: 'Admission Number *',
                                  hintText: 'e.g. 19JE0001, 93/ME/012, or ISM-1234',
                                  helperText:
                                      'Allowed: 4-20 chars (letters, numbers, "/", "-")',
                                  suffixIcon: _buildAdmissionSuffixIcon(),
                                ),
                                validator: (v) {
                                  if (_dontRememberAdmission) return null;
                                  final val = v?.trim() ?? '';
                                  if (val.isEmpty) {
                                    return 'Admission number is required';
                                  }
                                  if (!Normalizers.isValidAdmissionNoFormat(val)) {
                                    return 'Allowed: 4-20 characters (letters, numbers, "/", "-")';
                                  }
                                  if (_admissionStatus ==
                                      AdmissionStatus.claimed) {
                                    return 'This admission number is already registered';
                                  }
                                  return null;
                                },
                              ),
                              if (_admissionError != null) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.tint(
                                      _admissionStatus == AdmissionStatus.claimed
                                          ? AppColors.warning
                                          : AppColors.error,
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: (_admissionStatus ==
                                                  AdmissionStatus.claimed
                                              ? AppColors.warning
                                              : AppColors.error)
                                          .withAlpha(120),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _admissionError!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _admissionStatus ==
                                                  AdmissionStatus.claimed
                                              ? AppColors.warning
                                              : AppColors.error,
                                        ),
                                      ),
                                      if (_admissionStatus ==
                                          AdmissionStatus.claimed) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                minimumSize: const Size(0, 32),
                                              ),
                                              onPressed: () => setState(() {
                                                _admissionNoController.clear();
                                                _admissionStatus =
                                                    AdmissionStatus.empty;
                                                _admissionError = null;
                                              }),
                                              child: const Text('Fix Number',
                                                  style: TextStyle(fontSize: 12)),
                                            ),
                                            const SizedBox(width: 8),
                                            FilledButton.tonal(
                                              style: FilledButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                minimumSize: const Size(0, 32),
                                              ),
                                              onPressed: _openClaimDialog,
                                              child: const Text(
                                                'Request Verification',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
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
                                  "Optional for older batches; verification will be routed to Alumni Cell for manual review.",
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
                                    _admissionStatus = AdmissionStatus.empty;
                                  }
                                }),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _contactController,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'Contact Mobile Number (+91) *',
                                hintText: 'e.g. +919876543210 or 9876543210',
                                suffixIcon: _phoneChecking
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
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
                              validator: (v) {
                                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                                return digits.length < 10
                                    ? 'Enter a valid 10-digit mobile number'
                                    : null;
                              },
                            ),
                            if (_phoneError != null) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.tint(AppColors.error, 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.error.withAlpha(120),
                                  ),
                                ),
                                child: Text(
                                  _phoneMaskedEmail != null
                                      ? 'Mobile already linked to account ($_phoneMaskedEmail).'
                                      : _phoneError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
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
                                  hintText: 'Enter WhatsApp number with country code',
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () {
                                  if (_phoneError != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: AppColors.error,
                                        content: Text(_phoneError!),
                                      ),
                                    );
                                    return;
                                  }
                                  if (_admissionStatus == AdmissionStatus.claimed) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        backgroundColor: AppColors.warning,
                                        content: Text(
                                            'Please fix admission number or submit verification claim before continuing.'),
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
                    // STEP 2: Academic & Career Credentials
                    Form(
                      key: _step2Key,
                      child: SectionCard(
                        title: 'Step 2: Heritage & Career',
                        subtitle: 'Academic degree and professional profile',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Primary Email
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Primary Email Address *',
                                hintText: 'Enter your active email address',
                                suffixIcon: _emailChecking
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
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
                                    color: AppColors.error.withAlpha(120),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            minimumSize: const Size(0, 32),
                                          ),
                                          onPressed: () => context.go('/login'),
                                          child: const Text('Log In',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            minimumSize: const Size(0, 32),
                                          ),
                                          onPressed: () async {
                                            final sm =
                                                ScaffoldMessenger.of(context);
                                            try {
                                              await ref
                                                  .read(authRepoProvider)
                                                  .resetPassword(
                                                    _emailController.text,
                                                  );
                                              sm.showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Password reset link sent to your email.',
                                                  ),
                                                ),
                                              );
                                            } catch (e) {
                                              sm.showSnackBar(
                                                SnackBar(
                                                  content: Text('Error: $e'),
                                                ),
                                              );
                                            }
                                          },
                                          child: const Text(
                                            'Forgot Password',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),

                            // Password with show/hide toggle & strength hint (Bug 2)
                            PasswordField(
                              controller: _passwordController,
                              labelText: 'Create Password *',
                              hintText: 'Minimum 6 characters',
                              showStrengthHint: true,
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.next,
                              validator: (v) => (v == null || v.length < 6)
                                  ? 'Password must be at least 6 characters'
                                  : null,
                            ),
                            const SizedBox(height: 14),

                            // Confirm Password with show/hide toggle & matching validator (Bug 2)
                            PasswordField(
                              controller: _confirmPasswordController,
                              labelText: 'Confirm Password *',
                              hintText: 'Re-enter your password',
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please confirm your password';
                                }
                                if (v != _passwordController.text) {
                                  return 'Passwords do not match';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),

                            // Alternate Email (Item 6)
                            TextFormField(
                              controller: _altEmailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Alternate Email ID (Optional)',
                                hintText: 'e.g. personal or work email',
                                helperText:
                                    'Used for account recovery and verified login',
                                suffixIcon: _altEmailChecking
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : (_altEmailAvailable
                                        ? const Icon(Icons.check_circle,
                                            color: AppColors.success)
                                        : (_altEmailError != null
                                            ? const Icon(Icons.error,
                                                color: AppColors.error)
                                            : null)),
                              ),
                              validator: (v) {
                                final val = v?.trim() ?? '';
                                if (val.isEmpty) return null;
                                if (!val.contains('@')) {
                                  return 'Enter a valid email ID';
                                }
                                if (val.toLowerCase() ==
                                    _emailController.text.trim().toLowerCase()) {
                                  return 'Alternate email cannot match primary email';
                                }
                                return null;
                              },
                            ),
                            if (_altEmailError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _altEmailError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),

                            // Alternate Phone (Item 6)
                            TextFormField(
                              controller: _altPhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'Alternate Phone Number (Optional)',
                                hintText: 'e.g. +919876543211',
                                helperText: 'Secondary contact number',
                                suffixIcon: _altPhoneChecking
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    : (_altPhoneAvailable
                                        ? const Icon(Icons.check_circle,
                                            color: AppColors.success)
                                        : (_altPhoneError != null
                                            ? const Icon(Icons.error,
                                                color: AppColors.error)
                                            : null)),
                              ),
                              validator: (v) {
                                final val = v?.trim() ?? '';
                                if (val.isEmpty) return null;
                                final digits =
                                    val.replaceAll(RegExp(r'\D'), '');
                                if (digits.length < 10) {
                                  return 'Enter at least 10 digits';
                                }
                                if (val == _contactController.text.trim()) {
                                  return 'Alternate phone cannot match primary phone';
                                }
                                return null;
                              },
                            ),
                            if (_altPhoneError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _altPhoneError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),

                            // Course Dropdown (Item 5 & Bug 1)
                            coursesAsync.when(
                              data: (courses) =>
                                  DropdownButtonFormField<CourseItem>(
                                initialValue: _selectedCourse,
                                decoration: const InputDecoration(
                                  labelText: 'Course / Programme *',
                                  hintText: 'Select your degree programme',
                                ),
                                items: courses.map((c) {
                                  return DropdownMenuItem(
                                    value: c,
                                    child: Text(c.name),
                                  );
                                }).toList(),
                                onChanged: (c) {
                                  setState(() {
                                    _selectedCourse = c;
                                    // Reset branch state whenever course changes (Bug 1)
                                    _selectedBranch = null;
                                    _isCustomBranch = false;
                                    _customBranchController.clear();
                                    _customYearsOfferedController.clear();
                                  });
                                },
                                validator: (v) => v == null
                                    ? 'Please select your course / programme'
                                    : null,
                              ),
                              loading: () => const LinearProgressIndicator(),
                              error: (err, stack) => Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Error loading courses',
                                      style: TextStyle(color: AppColors.error),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        ref.refresh(coursesProvider),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Custom Course Name if 'Other course'
                            if (_selectedCourse?.code == 'OTHER') ...[
                              TextFormField(
                                controller: _customCourseController,
                                decoration: const InputDecoration(
                                  labelText: 'Course Name *',
                                  hintText:
                                      'e.g. Executive MBA, Diploma, etc.',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Enter course name (2-80 characters)'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Branch Dropdown with Shimmer, Retry, Empty-State & Not Listed Option (Bug 1)
                            if (_selectedCourse != null &&
                                _selectedCourse?.code != 'OTHER') ...[
                              branchesAsync?.when(
                                    data: (branches) {
                                      final isBranchEmpty = branches.isEmpty;
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (isBranchEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  bottom: 6),
                                              child: Text(
                                                'No branches found for this course. Use the custom option below.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.warning
                                                      .withAlpha(220),
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ),
                                          DropdownButtonFormField<String>(
                                            initialValue: _isCustomBranch
                                                ? '__CUSTOM__'
                                                : _selectedBranch?.id,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Branch / Specialisation *',
                                              hintText:
                                                  'Select branch or write custom below',
                                            ),
                                            items: [
                                              ...branches.map((b) {
                                                return DropdownMenuItem(
                                                  value: b.id,
                                                  child: Text(
                                                    b.isDiscontinued
                                                        ? '${b.name} (Discontinued)'
                                                        : b.name,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                );
                                              }),
                                              const DropdownMenuItem(
                                                value: '__CUSTOM__',
                                                child: Text(
                                                  'My branch is not listed / discontinued: write it here',
                                                  style: TextStyle(
                                                    fontStyle: FontStyle.italic,
                                                    color: AppColors.heritageGold,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (val) {
                                              setState(() {
                                                if (val == '__CUSTOM__') {
                                                  _isCustomBranch = true;
                                                  _selectedBranch = null;
                                                } else {
                                                  _isCustomBranch = false;
                                                  _selectedBranch = branches
                                                      .where((b) => b.id == val)
                                                      .firstOrNull;
                                                }
                                              });
                                            },
                                            validator: (v) =>
                                                (v == null || v.isEmpty)
                                                    ? 'Please select your branch'
                                                    : null,
                                          ),
                                        ],
                                      );
                                    },
                                    loading: () => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        border:
                                            Border.all(color: AppColors.line),
                                      ),
                                      child: const Row(
                                        children: [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.heritageGold,
                                            ),
                                          ),
                                          SizedBox(width: 12),
                                          Text(
                                            'Loading branches...',
                                            style: TextStyle(
                                              color: AppColors.muted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    error: (err, stack) => Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.tint(
                                            AppColors.error, 0.08),
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        border: Border.all(
                                            color: AppColors.error
                                                .withAlpha(80)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.error_outline,
                                                size: 18,
                                                color: AppColors.error,
                                              ),
                                              const SizedBox(width: 8),
                                              const Expanded(
                                                child: Text(
                                                  'Unable to load branches',
                                                  style: TextStyle(
                                                    color: AppColors.error,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                              TextButton.icon(
                                                onPressed: () => ref.refresh(
                                                  branchesProvider(
                                                    _selectedCourse!.id,
                                                  ),
                                                ),
                                                icon: const Icon(
                                                  Icons.refresh,
                                                  size: 16,
                                                ),
                                                label: const Text('Retry'),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          DropdownButtonFormField<String>(
                                            initialValue: _isCustomBranch
                                                ? '__CUSTOM__'
                                                : null,
                                            decoration: const InputDecoration(
                                              labelText: 'Branch fallback',
                                            ),
                                            items: const [
                                              DropdownMenuItem(
                                                value: '__CUSTOM__',
                                                child: Text(
                                                  'My branch is not listed / discontinued: write it here',
                                                  style: TextStyle(
                                                    fontStyle: FontStyle.italic,
                                                    color:
                                                        AppColors.heritageGold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (val) {
                                              setState(() {
                                                _isCustomBranch = true;
                                                _selectedBranch = null;
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ) ??
                                  const SizedBox.shrink(),
                              const SizedBox(height: 14),
                            ],

                            // Custom Branch Fallback fields
                            if (_isCustomBranch ||
                                _selectedCourse?.code == 'OTHER') ...[
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.tint(
                                    AppColors.deepNavy,
                                    0.04,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.line),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Custom / Discontinued Branch Details',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: AppColors.deepNavy,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextFormField(
                                      controller: _customBranchController,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Branch name (as it was when you studied) *',
                                        helperText:
                                            'If your branch has been discontinued or renamed, enter it here',
                                      ),
                                      validator: (v) => (v == null ||
                                              v.trim().length < 3)
                                          ? 'Enter branch name (3-100 characters)'
                                          : null,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller:
                                          _customYearsOfferedController,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Years it was offered (approx. optional)',
                                        hintText: 'e.g. 1975-2005',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Passout / Batch Year (Item 4)
                            DropdownButtonFormField<int>(
                              initialValue: _selectedBatchYear,
                              decoration: const InputDecoration(
                                labelText: 'Passout / Batch Year *',
                                helperText: 'First graduating batch: 1930',
                              ),
                              items: List.generate(
                                currentYear - 1930 + 1,
                                (i) {
                                  final year = currentYear - i;
                                  return DropdownMenuItem(
                                    value: year,
                                    child: Text('$year'),
                                  );
                                },
                              ),
                              onChanged: (v) => setState(
                                () => _selectedBatchYear = v ?? currentYear,
                              ),
                              validator: (v) {
                                if (v == null || v < 1930 || v > currentYear) {
                                  return 'Please select a year between 1930 and $currentYear';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Retired Alumni Switch (Item 7)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tint(
                                  AppColors.heritageGold,
                                  0.08,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.heritageGold.withAlpha(80),
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'I am retired',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AppColors.deepNavy,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Provides recognition chip & relabels past employment',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  value: _isRetired,
                                  onChanged: (v) => setState(() => _isRetired = v),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Animated Professional / Retired Fields (Item 7)
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              child: Column(
                                key: ValueKey<bool>(_isRetired),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _designationController,
                                    decoration: InputDecoration(
                                      labelText: _isRetired
                                          ? 'Previous Designation *'
                                          : 'Current Designation',
                                      hintText: _isRetired
                                          ? 'e.g. Chief Mining Engineer, Director'
                                          : 'e.g. Senior Software Engineer, Director',
                                    ),
                                    validator: (v) {
                                      if (_isRetired &&
                                          (v == null || v.trim().isEmpty)) {
                                        return 'Previous designation is required';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _organisationController,
                                    decoration: InputDecoration(
                                      labelText: _isRetired
                                          ? 'Previous Organisation (from which you retired) *'
                                          : 'Company / Organisation',
                                      hintText: _isRetired
                                          ? 'e.g. Coal India Ltd., ONGC'
                                          : 'e.g. Google, Tata Steel',
                                    ),
                                    validator: (v) {
                                      if (_isRetired &&
                                          (v == null || v.trim().isEmpty)) {
                                        return 'Previous organisation is required';
                                      }
                                      return null;
                                    },
                                  ),
                                  if (_isRetired) ...[
                                    const SizedBox(height: 14),
                                    DropdownButtonFormField<int>(
                                      initialValue: _selectedRetirementYear,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Year of Retirement (Optional)',
                                      ),
                                      items: List.generate(
                                        currentYear - 1950 + 1,
                                        (i) {
                                          final yr = currentYear - i;
                                          return DropdownMenuItem(
                                            value: yr,
                                            child: Text('$yr'),
                                          );
                                        },
                                      ),
                                      onChanged: (yr) => setState(
                                        () => _selectedRetirementYear = yr,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Location Fields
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
