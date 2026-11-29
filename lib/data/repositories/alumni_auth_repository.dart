import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/normalizers.dart';
import '../models/alumni_profile.dart';

class RegistrationException implements Exception {
  final String code; // EMAIL_EXISTS, PHONE_EXISTS, ADMISSION_NO_CLAIMED, VALIDATION_ERROR, etc.
  final String? field;
  final String message;
  final Map<String, dynamic>? hint;
  final String? existingProfileId;

  RegistrationException({
    required this.code,
    this.field,
    required this.message,
    this.hint,
    this.existingProfileId,
  });

  @override
  String toString() => message;
}

class AlumniAuthRepository {
  final SupabaseClient _client;
  AlumniAuthRepository(this._client);

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  /// Sign in with password using primary email, registered mobile, or verified alternate email.
  /// Failures return a generic "Invalid credentials" error without exposing identifier existence.
  Future<void> signInWithPassword(String identifier, String password) async {
    final cleanId = identifier.trim();
    if (cleanId.isEmpty || password.isEmpty) {
      throw Exception('Invalid credentials');
    }

    String loginEmail = cleanId;

    // Resolve identifier server-side (handles mobile numbers and verified alternate emails)
    try {
      final res = await _client.rpc(
        'resolve_login_identifier',
        params: {'p_identifier': cleanId},
      );
      if (res != null && res.toString().isNotEmpty) {
        loginEmail = res.toString();
      } else if (!cleanId.contains('@')) {
        // If not an email and could not be resolved to a registered account, fail generically
        throw Exception('Invalid credentials');
      }
    } catch (e) {
      if (e.toString().contains('Invalid credentials')) rethrow;
      // Fallback: try cleanId directly if RPC is unavailable
    }

    try {
      await _client.auth.signInWithPassword(
        email: loginEmail,
        password: password,
      );
    } catch (_) {
      throw Exception('Invalid credentials');
    }
  }

  Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: 'iitism-alumni://auth/reset-password',
    );
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  Future<AlumniProfile?> fetchProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    Map<String, dynamic>? data;
    try {
      data = await _client
          .from('profiles')
          .select('*, courses(name), branches(name)')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      try {
        data = await _client
            .from('profiles')
            .select('*')
            .eq('id', user.id)
            .maybeSingle();
      } catch (_) {}
    }

    if (data != null) {
      return AlumniProfile.fromMap(data);
    }

    final meta = user.userMetadata ?? {};
    return AlumniProfile(
      id: user.id,
      fullName: meta['full_name'] as String? ?? 'Alumnus',
      email: user.email ?? '',
      admissionNo: meta['admission_no'] as String?,
      contactNo: meta['contact_no'] as String?,
      whatsappNo: meta['whatsapp_no'] as String?,
      batchYear: meta['batch_year'] as int?,
      currentPosition: meta['current_position'] as String? ?? 'Alumnus',
      organisation: meta['organisation'] as String? ?? 'IIT (ISM) Dhanbad',
      verificationStatus: meta['verification_status'] as String? ?? 'pending',
    );
  }

  // Official Fallback Lists for offline or instantaneous rendering
  static const List<Department> officialDepartments = [
    Department(id: 'agl', name: 'Applied Geology', code: 'AGL'),
    Department(id: 'agp', name: 'Applied Geophysics', code: 'AGP'),
    Department(id: 'che', name: 'Chemical Engineering', code: 'CHE'),
    Department(id: 'chy', name: 'Chemistry & Chemical Biology', code: 'CHY'),
    Department(id: 'civ', name: 'Civil Engineering', code: 'CIV'),
    Department(id: 'cse', name: 'Computer Science & Engineering', code: 'CSE'),
    Department(id: 'ele', name: 'Electrical Engineering', code: 'ELE'),
    Department(id: 'ece', name: 'Electronics Engineering', code: 'ECE'),
    Department(id: 'ese', name: 'Environmental Science & Engineering', code: 'ESE'),
    Department(id: 'fmme', name: 'Fuel, Minerals & Metallurgical Engineering', code: 'FMME'),
    Department(id: 'hss', name: 'Humanities & Social Sciences', code: 'HSS'),
    Department(id: 'ms', name: 'Management Studies & Industrial Engineering', code: 'MS'),
    Department(id: 'mnc', name: 'Mathematics & Computing', code: 'M&C'),
    Department(id: 'mec', name: 'Mechanical Engineering', code: 'MEC'),
    Department(id: 'min', name: 'Mining Engineering', code: 'MIN'),
    Department(id: 'mme', name: 'Mining Machinery Engineering', code: 'MME'),
    Department(id: 'pe', name: 'Petroleum Engineering', code: 'PE'),
    Department(id: 'phy', name: 'Physics', code: 'PHY'),
  ];

  static const List<CourseItem> officialCourses = [
    CourseItem(id: 'c1000000-0000-0000-0000-000000000001', name: 'B.Tech', code: 'BTECH', sortOrder: 1),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000002', name: 'M.Tech', code: 'MTECH', sortOrder: 2),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000003', name: 'B.Tech + M.Tech (Dual Degree)', code: 'DUAL', sortOrder: 3),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000004', name: 'Integrated M.Tech', code: 'INT_MTECH', sortOrder: 4),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000005', name: 'M.Sc.', code: 'MSC', sortOrder: 5),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000006', name: 'M.Sc. Tech.', code: 'MSC_TECH', sortOrder: 6),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000007', name: 'MBA', code: 'MBA', sortOrder: 7),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000008', name: 'Ph.D.', code: 'PHD', sortOrder: 8),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000009', name: 'Associateship / Diploma (Historical)', code: 'DIPLOMA', sortOrder: 9),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000010', name: 'Other course (not listed)', code: 'OTHER', sortOrder: 10),
  ];

  Future<List<CourseItem>> fetchCourses() async {
    try {
      final data = await _client
          .from('courses')
          .select('*')
          .eq('is_active', true)
          .order('sort_order');
      final list = (data as List).map((m) => CourseItem.fromMap(m)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}
    return officialCourses;
  }

  Future<List<BranchItem>> fetchBranches(String courseId) async {
    try {
      final data = await _client
          .from('branches')
          .select('*')
          .eq('course_id', courseId)
          .eq('is_active', true)
          .order('sort_order')
          .order('name');
      final list = (data as List).map((m) => BranchItem.fromMap(m)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}
    return [];
  }

  Future<List<Department>> fetchDepartments() async {
    try {
      final data = await _client.from('departments').select('*').order('name');
      final list = (data as List).map((m) => Department.fromMap(m)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}
    return officialDepartments;
  }

  Future<Map<String, dynamic>> checkAvailability({
    String? email,
    String? phone,
    String? admissionNo,
    String? altEmail,
    String? altPhone,
  }) async {
    try {
      final res = await _client.rpc(
        'check_registration_availability',
        params: {
          'p_email': email != null && email.trim().isNotEmpty
              ? Normalizers.normalizeEmail(email)
              : null,
          'p_phone': phone != null && phone.trim().isNotEmpty
              ? Normalizers.normalizePhone(phone)
              : null,
          'p_admission_no': admissionNo != null && admissionNo.trim().isNotEmpty
              ? Normalizers.normalizeAdmissionNo(admissionNo)
              : null,
          'p_alt_email': altEmail != null && altEmail.trim().isNotEmpty
              ? Normalizers.normalizeEmail(altEmail)
              : null,
          'p_alt_phone': altPhone != null && altPhone.trim().isNotEmpty
              ? Normalizers.normalizePhone(altPhone)
              : null,
        },
      );
      if (res is Map<String, dynamic>) {
        return res;
      }
    } catch (_) {
      // Direct profiles query fallback
      try {
        if (email != null && email.trim().isNotEmpty) {
          final norm = Normalizers.normalizeEmail(email);
          final rows = await _client
              .from('profiles')
              .select('id, email')
              .or('email_normalized.eq.$norm,email.ilike.$norm')
              .limit(1);
          if ((rows as List).isNotEmpty) {
            return {
              'available': false,
              'code': 'EMAIL_EXISTS',
              'field': 'email',
              'message':
                  'This email is already registered. Please log in or reset your password.',
            };
          }
        }
        if (phone != null && phone.trim().isNotEmpty) {
          final p = Normalizers.normalizePhone(phone);
          final rows = await _client
              .from('profiles')
              .select('id, email, contact_no, contact_e164')
              .or('contact_e164.eq.$p,contact_no.eq.$p')
              .limit(1);
          if ((rows as List).isNotEmpty) {
            final masked = rows.first['email'] != null
                ? Normalizers.maskEmail(rows.first['email'])
                : '•••••@email.com';
            return {
              'available': false,
              'code': 'PHONE_EXISTS',
              'field': 'contact_no',
              'message':
                  'This mobile number is already linked to an alumni account ($masked). Log in, or use a different number.',
              'hint': {'maskedEmail': masked},
            };
          }
        }
        if (admissionNo != null && admissionNo.trim().isNotEmpty) {
          final adm = Normalizers.normalizeAdmissionNo(admissionNo);
          if (adm != null) {
            final rows = await _client
                .from('profiles')
                .select('id, email')
                .or('admission_no_normalized.eq.$adm,admission_no.ilike.$adm')
                .limit(1);
            if ((rows as List).isNotEmpty) {
              return {
                'available': false,
                'code': 'ADMISSION_NO_CLAIMED',
                'field': 'admission_no',
                'existing_profile_id': rows.first['id'],
                'message':
                    'This admission number is already registered. If this is you, submit a verification request; if you made a typo, please correct it.',
              };
            }
          }
        }
      } catch (_) {}
    }
    return {'available': true, 'code': 'AVAILABLE'};
  }

  Future<void> submitAlumniClaim({
    required String admissionNo,
    required String existingProfileId,
    required Map<String, dynamic> claimantDetails,
  }) async {
    await _client.from('alumni_claims').insert({
      'admission_no': Normalizers.normalizeAdmissionNo(admissionNo) ??
          admissionNo.trim().toUpperCase(),
      'existing_profile_id': existingProfileId,
      'claimant_details': claimantDetails,
      'status': 'pending',
    });
  }

  Future<Map<String, dynamic>> registerAlumni({
    required String email,
    required String password,
    required String fullName,
    String? admissionNo,
    required String contactNo,
    required String whatsappNo,
    String? departmentId,
    String? courseId,
    String? branchId,
    String? courseCustom,
    String? branchCustom,
    String? branchYearsOffered,
    String? altEmail,
    String? altPhone,
    bool isRetired = false,
    int? retirementYear,
    int? batchYear,
    String? currentPosition,
    String? organisation,
    String? addressLine,
    String? city,
    String? state,
    String country = 'India',
    String? pincode,
  }) async {
    final emailNorm = Normalizers.normalizeEmail(email);
    final phoneE164 = Normalizers.normalizePhone(contactNo);
    final admNorm = Normalizers.normalizeAdmissionNo(admissionNo);
    final nameClean = Normalizers.normalizeName(fullName);
    final whatsappClean = Normalizers.normalizePhone(whatsappNo);
    final altEmailNorm = altEmail != null && altEmail.trim().isNotEmpty
        ? Normalizers.normalizeEmail(altEmail)
        : null;
    final altPhoneE164 = altPhone != null && altPhone.trim().isNotEmpty
        ? Normalizers.normalizePhone(altPhone)
        : null;

    // Check availability
    final avail = await checkAvailability(
      email: emailNorm,
      phone: phoneE164,
      admissionNo: admNorm,
      altEmail: altEmailNorm,
      altPhone: altPhoneE164,
    );

    if (avail['available'] == false) {
      throw RegistrationException(
        code: avail['code']?.toString() ?? 'VALIDATION_ERROR',
        field: avail['field']?.toString(),
        message: avail['message']?.toString() ?? 'Validation failed',
        hint: avail['hint'] is Map
            ? Map<String, dynamic>.from(avail['hint'])
            : null,
        existingProfileId: avail['existing_profile_id']?.toString(),
      );
    }

    final payload = {
      // Both camelCase and snake_case supported
      'email': emailNorm,
      'password': password,
      'fullName': nameClean,
      'full_name': nameClean,
      'admissionNo': admNorm,
      'admission_no': admNorm,
      'contactNo': phoneE164,
      'contact_no': phoneE164,
      'whatsappNo': whatsappClean.isNotEmpty ? whatsappClean : phoneE164,
      'whatsapp_no': whatsappClean.isNotEmpty ? whatsappClean : phoneE164,
      'departmentId': departmentId,
      'department_id': departmentId,
      'courseId': courseId,
      'course_id': courseId,
      'branchId': branchId,
      'branch_id': branchId,
      'courseCustom': courseCustom?.trim(),
      'course_custom': courseCustom?.trim(),
      'branchCustom': branchCustom?.trim(),
      'branch_custom': branchCustom?.trim(),
      'branchYearsOffered': branchYearsOffered?.trim(),
      'branch_years_offered': branchYearsOffered?.trim(),
      'altEmail': altEmailNorm,
      'alt_email': altEmailNorm,
      'altPhone': altPhoneE164,
      'alt_phone': altPhoneE164,
      'isRetired': isRetired,
      'is_retired': isRetired,
      'retirementYear': retirementYear,
      'retirement_year': retirementYear,
      'batchYear': batchYear,
      'batch_year': batchYear,
      'currentPosition': currentPosition?.trim(),
      'current_position': currentPosition?.trim(),
      'organisation': organisation?.trim(),
      'addressLine': addressLine?.trim(),
      'address_line': addressLine?.trim(),
      'city': city?.trim(),
      'state': state?.trim(),
      'country': country,
      'pincode': pincode?.trim(),
      'role': 'alumni',
      'verification_status': 'pending',
    };

    // 1. Edge Function (authoritative atomic transaction and rollback)
    try {
      final url = Uri.parse(
        '${AppConfig.supabaseUrl}/functions/v1/alumni-register',
      );
      final res = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
        },
        body: jsonEncode(payload),
      );

      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['ok'] == false || res.statusCode >= 400) {
          throw RegistrationException(
            code: decoded['code']?.toString() ?? 'SERVER_ERROR',
            field: decoded['field']?.toString(),
            message: decoded['message']?.toString() ??
                decoded['error']?.toString() ??
                'Registration error',
            hint: decoded['hint'] is Map
                ? Map<String, dynamic>.from(decoded['hint'])
                : null,
            existingProfileId: decoded['existingProfileId']?.toString(),
          );
        }
        return decoded;
      }
    } on RegistrationException {
      rethrow;
    } catch (e) {
      if (e is RegistrationException) rethrow;
    }

    // 2. Direct Supabase Auth signUp fallback (INSERT ONLY, NEVER UPSERT)
    String? possibleDuplicateOf;
    String duplicateReviewStatus = 'none';

    if (batchYear != null) {
      try {
        var query = _client
            .from('profiles')
            .select('id, full_name, batch_year')
            .eq('batch_year', batchYear);

        if (branchId != null) {
          query = query.eq('branch_id', branchId);
        } else if (departmentId != null) {
          query = query.eq('department_id', departmentId);
        }

        final matches = await query;
        for (final m in matches as List) {
          final mName = m['full_name']?.toString() ?? '';
          if (Normalizers.nameMatchKey(mName) ==
              Normalizers.nameMatchKey(nameClean)) {
            possibleDuplicateOf = m['id']?.toString();
            duplicateReviewStatus = 'pending';
            break;
          }
        }
      } catch (_) {}
    }

    final authRes = await _client.auth.signUp(
      email: emailNorm,
      password: password,
      data: {
        'full_name': nameClean,
        'contact_no': phoneE164,
        'admission_no': admNorm,
        'role': 'alumni',
      },
    );

    if (authRes.user == null) {
      throw RegistrationException(
        code: 'AUTH_ERROR',
        message: 'Could not create account with provided credentials.',
      );
    }

    final userId = authRes.user!.id;

    try {
      await _client.from('profiles').insert({
        'id': userId,
        'full_name': nameClean,
        'email': emailNorm,
        'email_normalized': emailNorm,
        'contact_no': phoneE164,
        'contact_e164': phoneE164,
        'whatsapp_no': whatsappClean,
        'admission_no': admNorm,
        'admission_no_normalized': admNorm,
        'alt_email': altEmailNorm,
        'alt_email_normalized': altEmailNorm,
        'alt_phone_e164': altPhoneE164,
        'alt_email_verified': false,
        'course_id': courseId,
        'branch_id': branchId,
        'course_custom': courseCustom?.trim(),
        'branch_custom': branchCustom?.trim(),
        'branch_years_offered': branchYearsOffered?.trim(),
        'branch_review_status': (branchCustom != null || courseCustom != null)
            ? 'pending'
            : 'none',
        'is_retired': isRetired,
        'retirement_year': retirementYear,
        'department_id': departmentId,
        'batch_year': batchYear,
        'current_position': currentPosition?.trim(),
        'organisation': organisation?.trim(),
        'address_line': addressLine?.trim(),
        'city': city?.trim(),
        'state': state?.trim(),
        'country': country,
        'pincode': pincode?.trim(),
        'role': 'alumni',
        'verification_status': 'pending',
        'possible_duplicate_of': possibleDuplicateOf,
        'duplicate_review_status': duplicateReviewStatus,
      });
    } on PostgrestException catch (pe) {
      if (pe.code == '23505' || pe.message.contains('unique')) {
        if (pe.message.contains('email')) {
          throw RegistrationException(
            code: 'EMAIL_EXISTS',
            field: 'email',
            message:
                'This email is already registered. Please log in or reset your password.',
          );
        } else if (pe.message.contains('contact')) {
          throw RegistrationException(
            code: 'PHONE_EXISTS',
            field: 'contact_no',
            message:
                'This mobile number is already linked to an alumni account.',
          );
        } else if (pe.message.contains('admission')) {
          throw RegistrationException(
            code: 'ADMISSION_NO_CLAIMED',
            field: 'admission_no',
            message: 'This admission number is already registered.',
          );
        }
      }
      throw RegistrationException(
        code: 'DATABASE_ERROR',
        message: pe.message,
      );
    }

    return {
      'ok': true,
      'userId': userId,
      'status': 'pending',
      'flagged': possibleDuplicateOf != null,
      'message': possibleDuplicateOf != null
          ? 'Your registration is under review.'
          : 'Registration submitted for verification',
    };
  }
}
