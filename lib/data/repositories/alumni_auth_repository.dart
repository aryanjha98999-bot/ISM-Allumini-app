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

  Future<void> signInWithPassword(String email, String password) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signInWithOtp(String email) async {
    await _client.auth.signInWithOtp(email: email.trim());
  }

  Future<void> verifyOtp(String email, String token) async {
    await _client.auth.verifyOTP(
      email: email.trim(),
      token: token.trim(),
      type: OtpType.magiclink,
    );
  }

  Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(email.trim());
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
          .select('*')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      // Safe fallback if profiles table query fails
    }

    final meta = user.userMetadata ?? {};
    final deptId = (data?['department_id'] ?? meta['department_id'])
        ?.toString();
    final deptObj = officialDepartments.firstWhere(
      (d) =>
          d.id == deptId ||
          d.name.toLowerCase() == (deptId ?? '').toLowerCase(),
      orElse: () =>
          const Department(id: '', name: 'IIT (ISM) Dhanbad', code: 'ISM'),
    );

    int? batchYear;
    final rawBatch = data?['batch_year'] ?? meta['batch_year'];
    if (rawBatch is int) {
      batchYear = rawBatch;
    } else if (rawBatch != null) {
      batchYear = int.tryParse(rawBatch.toString());
    }

    final fullName =
        data?['full_name'] as String? ??
        meta['full_name'] as String? ??
        (user.email != null && user.email!.contains('@')
            ? user.email!.split('@').first
            : 'Alumnus');

    return AlumniProfile(
      id: user.id,
      fullName: fullName,
      email: user.email ?? data?['email'] as String? ?? '',
      admissionNo:
          data?['admission_no'] as String? ?? meta['admission_no'] as String?,
      contactNo:
          data?['contact_no'] as String? ?? meta['contact_no'] as String?,
      whatsappNo:
          data?['whatsapp_no'] as String? ?? meta['whatsapp_no'] as String?,
      departmentId: deptId,
      departmentName: deptObj.name,
      batchYear: batchYear ?? 2020,
      currentPosition:
          data?['current_position'] as String? ??
          meta['current_position'] as String? ??
          'Alumnus',
      organisation:
          data?['organisation'] as String? ??
          meta['organisation'] as String? ??
          'IIT (ISM) Dhanbad',
      addressLine:
          data?['address_line'] as String? ??
          meta['address_line'] as String? ??
          'Dhanbad, Jharkhand',
      city: data?['city'] as String? ?? meta['city'] as String? ?? 'Dhanbad',
      state:
          data?['state'] as String? ?? meta['state'] as String? ?? 'Jharkhand',
      country:
          data?['country'] as String? ?? meta['country'] as String? ?? 'India',
      pincode:
          data?['pincode'] as String? ?? meta['pincode'] as String? ?? '826004',
      photoUrl: data?['photo_url'] as String? ?? meta['photo_url'] as String?,
      verificationStatus:
          data?['verification_status'] as String? ??
          meta['verification_status'] as String? ??
          'pending',
    );
  }

  // Authoritative fallback list of official IIT (ISM) Dhanbad departments
  static const List<Department> officialDepartments = [
    Department(id: 'agl', name: 'Applied Geology', code: 'AGL'),
    Department(id: 'agp', name: 'Applied Geophysics', code: 'AGP'),
    Department(id: 'che', name: 'Chemical Engineering', code: 'CHE'),
    Department(id: 'chy', name: 'Chemistry & Chemical Biology', code: 'CHY'),
    Department(id: 'civ', name: 'Civil Engineering', code: 'CIV'),
    Department(id: 'cse', name: 'Computer Science & Engineering', code: 'CSE'),
    Department(id: 'ele', name: 'Electrical Engineering', code: 'ELE'),
    Department(id: 'ece', name: 'Electronics Engineering', code: 'ECE'),
    Department(
      id: 'ese',
      name: 'Environmental Science & Engineering',
      code: 'ESE',
    ),
    Department(
      id: 'fmme',
      name: 'Fuel, Minerals & Metallurgical Engineering',
      code: 'FMME',
    ),
    Department(id: 'hss', name: 'Humanities & Social Sciences', code: 'HSS'),
    Department(
      id: 'ms',
      name: 'Management Studies & Industrial Engineering',
      code: 'MS',
    ),
    Department(id: 'mnc', name: 'Mathematics & Computing', code: 'M&C'),
    Department(id: 'mec', name: 'Mechanical Engineering', code: 'MEC'),
    Department(id: 'min', name: 'Mining Engineering', code: 'MIN'),
    Department(id: 'mme', name: 'Mining Machinery Engineering', code: 'MME'),
    Department(id: 'pe', name: 'Petroleum Engineering', code: 'PE'),
    Department(id: 'phy', name: 'Physics', code: 'PHY'),
  ];

  Future<List<Department>> fetchDepartments() async {
    try {
      final data = await _client.from('departments').select('*').order('name');
      final list = (data as List).map((m) => Department.fromMap(m)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {
      // Schema cache or table pending; use authoritative official list
    }
    return officialDepartments;
  }

  Future<Map<String, dynamic>> checkAvailability({
    String? email,
    String? phone,
    String? admissionNo,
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
          'p_admission_no':
              admissionNo != null && admissionNo.trim().isNotEmpty
                  ? Normalizers.normalizeAdmissionNo(admissionNo)
                  : null,
        },
      );
      if (res is Map<String, dynamic>) {
        return res;
      }
    } catch (_) {
      // Offline or RPC fallback: query profiles directly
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
          final e164 = Normalizers.normalizePhone(phone);
          final rows = await _client
              .from('profiles')
              .select('id, email, contact_no, contact_e164')
              .or('contact_e164.eq.$e164,contact_no.eq.${phone.trim()}')
              .limit(1);
          if ((rows as List).isNotEmpty) {
            final masked =
                Normalizers.maskEmail(rows.first['email']?.toString());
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

    // Pre-check availability
    final avail = await checkAvailability(
      email: emailNorm,
      phone: phoneE164,
      admissionNo: admNorm,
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

    final meta = {
      'full_name': nameClean,
      'admission_no': admNorm,
      'contact_no': phoneE164,
      'whatsapp_no': whatsappClean.isNotEmpty ? whatsappClean : phoneE164,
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
    };

    // 1. Try edge function first (authoritative server-side check and atomic transaction)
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
        body: jsonEncode({
          'email': emailNorm,
          'password': password,
          ...meta,
        }),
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
      // If error was RegistrationException, rethrow
      if (e is RegistrationException) rethrow;
    }

    // 2. Direct Supabase Auth signUp fallback (INSERT ONLY, NEVER UPSERT)
    // Check soft match on name + dept + batch
    String? possibleDuplicateOf;
    String duplicateReviewStatus = 'none';

    if (departmentId != null && batchYear != null) {
      try {
        final matches = await _client
            .from('profiles')
            .select('id, full_name')
            .eq('department_id', departmentId)
            .eq('batch_year', batchYear);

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
      data: meta,
    );

    if (authRes.user == null) {
      throw RegistrationException(
        code: 'AUTH_ERROR',
        message: 'Could not create account with provided credentials.',
      );
    }

    try {
      // Must be an insert only - NEVER upsert, never overwrite
      await _client.from('profiles').insert({
        'id': authRes.user!.id,
        'email': emailNorm,
        'email_normalized': emailNorm,
        'contact_e164': phoneE164,
        'admission_no_normalized': admNorm,
        'possible_duplicate_of': possibleDuplicateOf,
        'duplicate_review_status': duplicateReviewStatus,
        ...meta,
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
      'userId': authRes.user?.id,
      'status': 'pending',
      'flagged': possibleDuplicateOf != null,
      'message': possibleDuplicateOf != null
          ? 'Your registration is under review.'
          : 'Registration submitted for verification',
    };
  }
}
