import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/normalizers.dart';
import '../models/alumni_profile.dart';

class RegistrationException implements Exception {
  final String code; // EMAIL_EXISTS, PHONE_EXISTS, ADMISSION_NO_CLAIMED, VALIDATION_ERROR, UNAVAILABLE, etc.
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

  /// Sign in with password using primary email or registered mobile number.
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
      // Record login timestamp for 5-day expiration enforcement
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'iitism_session_login_timestamp_ms',
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      throw Exception('Invalid credentials');
    }
  }

  /// Checks if current login session is older than 5 days.
  /// If expired, signs out and returns true.
  Future<bool> checkAndEnforceSessionExpiry() async {
    final session = _client.auth.currentSession;
    if (session == null) return false;

    final prefs = await SharedPreferences.getInstance();
    final loginMs = prefs.getInt('iitism_session_login_timestamp_ms');

    // If login timestamp was missing (e.g. legacy session), set to session created_at or now
    if (loginMs == null) {
      await prefs.setInt(
        'iitism_session_login_timestamp_ms',
        DateTime.now().millisecondsSinceEpoch,
      );
      return false;
    }

    final loginDate = DateTime.fromMillisecondsSinceEpoch(loginMs);
    final now = DateTime.now();
    const maxAge = Duration(days: 5);

    if (now.difference(loginDate) > maxAge) {
      await signOut();
      return true;
    }
    return false;
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('iitism_session_login_timestamp_ms');
    await prefs.remove('iitism_local_activities');
    await prefs.remove('iitism_local_donations');
    await prefs.remove('iitism_local_bookings');
    await _client.auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    // Web: Use AppConfig.webBaseUrl or production web URL, never localhost
    // Mobile: Use iitism-alumni://reset-password
    final redirectUrl = kIsWeb
        ? '${AppConfig.webBaseUrl.isNotEmpty ? AppConfig.webBaseUrl : "https://iitism-alumni.supabase.co"}/reset-password'
        : 'iitism-alumni://reset-password';

    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirectUrl,
    );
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
    } catch (e) {
      debugPrint('Error fetching profile: $e');
    }

    if (data != null) {
      final courseIdStr = data['course_id']?.toString();
      final branchIdStr = data['branch_id']?.toString();
      // If course_name or branch_name is missing, try enriching from caches
      if (data['course_name'] == null && courseIdStr != null) {
        final courses = await fetchCourses();
        final c = courses.where((item) => item.id == courseIdStr).firstOrNull;
        if (c != null) data['course_name'] = c.name;
      }
      if (data['branch_name'] == null && branchIdStr != null && courseIdStr != null) {
        final branches = await fetchBranches(courseIdStr);
        final b = branches.where((item) => item.id == branchIdStr).firstOrNull;
        if (b != null) data['branch_name'] = b.name;
      }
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
    CourseItem(id: 'c1000000-0000-0000-0000-000000000001', name: 'Bachelor of Technology (B.Tech)', code: 'BTECH', sortOrder: 1),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000002', name: 'Master of Technology (M.Tech)', code: 'MTECH', sortOrder: 2),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000003', name: 'Dual Degree (B.Tech + M.Tech)', code: 'DUAL', sortOrder: 3),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000004', name: 'Integrated M.Tech', code: 'INT_MTECH', sortOrder: 4),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000005', name: 'Master of Science (M.Sc.)', code: 'MSC', sortOrder: 5),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000006', name: 'M.Sc. Tech.', code: 'MSC_TECH', sortOrder: 6),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000007', name: 'MBA', code: 'MBA', sortOrder: 7),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000008', name: 'Ph.D.', code: 'PHD', sortOrder: 8),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000009', name: 'Associateship / Diploma (Historical)', code: 'DIPLOMA', sortOrder: 9),
    CourseItem(id: 'c1000000-0000-0000-0000-000000000010', name: 'Other course (not listed)', code: 'OTHER', sortOrder: 10),
  ];

  static const Map<String, List<BranchItem>> officialBranches = {
    // BTECH
    'c1000000-0000-0000-0000-000000000001': [
      BranchItem(id: 'b-btech-1', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Chemical Engineering'),
      BranchItem(id: 'b-btech-2', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Civil Engineering'),
      BranchItem(id: 'b-btech-3', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Computer Science & Engineering'),
      BranchItem(id: 'b-btech-4', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Electrical Engineering'),
      BranchItem(id: 'b-btech-5', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Electronics & Communication Engineering'),
      BranchItem(id: 'b-btech-6', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Engineering Physics'),
      BranchItem(id: 'b-btech-7', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Environmental Science & Engineering'),
      BranchItem(id: 'b-btech-8', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Mathematics & Computing'),
      BranchItem(id: 'b-btech-9', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Mechanical Engineering'),
      BranchItem(id: 'b-btech-10', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Mineral & Metallurgical Engineering'),
      BranchItem(id: 'b-btech-11', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Mining Engineering'),
      BranchItem(id: 'b-btech-12', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Mining Machinery Engineering'),
      BranchItem(id: 'b-btech-13', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Petroleum Engineering'),
      BranchItem(id: 'b-btech-14', courseId: 'c1000000-0000-0000-0000-000000000001', name: 'Fuel Engineering (Discontinued)', isDiscontinued: true, yearsOfferedApprox: '1970-2005'),
    ],
    // MTECH
    'c1000000-0000-0000-0000-000000000002': [
      BranchItem(id: 'b-mtech-1', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Computer Science & Engineering'),
      BranchItem(id: 'b-mtech-2', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'VLSI Design'),
      BranchItem(id: 'b-mtech-3', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Power Systems'),
      BranchItem(id: 'b-mtech-4', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Mining Engineering'),
      BranchItem(id: 'b-mtech-5', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Mineral Engineering'),
      BranchItem(id: 'b-mtech-6', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Petroleum Engineering'),
      BranchItem(id: 'b-mtech-7', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Geoexploration'),
      BranchItem(id: 'b-mtech-8', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Environmental Science & Engineering'),
      BranchItem(id: 'b-mtech-9', courseId: 'c1000000-0000-0000-0000-000000000002', name: 'Remote Sensing & GIS'),
    ],
    // DUAL
    'c1000000-0000-0000-0000-000000000003': [
      BranchItem(id: 'b-dual-1', courseId: 'c1000000-0000-0000-0000-000000000003', name: 'Computer Science & Engineering'),
      BranchItem(id: 'b-dual-2', courseId: 'c1000000-0000-0000-0000-000000000003', name: 'Mining Engineering'),
      BranchItem(id: 'b-dual-3', courseId: 'c1000000-0000-0000-0000-000000000003', name: 'Mineral Engineering'),
      BranchItem(id: 'b-dual-4', courseId: 'c1000000-0000-0000-0000-000000000003', name: 'Petroleum Engineering'),
    ],
    // INT_MTECH
    'c1000000-0000-0000-0000-000000000004': [
      BranchItem(id: 'b-int-1', courseId: 'c1000000-0000-0000-0000-000000000004', name: 'Applied Geology'),
      BranchItem(id: 'b-int-2', courseId: 'c1000000-0000-0000-0000-000000000004', name: 'Applied Geophysics'),
    ],
    // MSC
    'c1000000-0000-0000-0000-000000000005': [
      BranchItem(id: 'b-msc-1', courseId: 'c1000000-0000-0000-0000-000000000005', name: 'Chemistry'),
      BranchItem(id: 'b-msc-2', courseId: 'c1000000-0000-0000-0000-000000000005', name: 'Mathematics & Computing'),
      BranchItem(id: 'b-msc-3', courseId: 'c1000000-0000-0000-0000-000000000005', name: 'Physics'),
    ],
    // MSC_TECH
    'c1000000-0000-0000-0000-000000000006': [
      BranchItem(id: 'b-msctech-1', courseId: 'c1000000-0000-0000-0000-000000000006', name: 'Applied Geology'),
      BranchItem(id: 'b-msctech-2', courseId: 'c1000000-0000-0000-0000-000000000006', name: 'Applied Geophysics'),
    ],
    // MBA
    'c1000000-0000-0000-0000-000000000007': [
      BranchItem(id: 'b-mba-1', courseId: 'c1000000-0000-0000-0000-000000000007', name: 'Business Analytics'),
      BranchItem(id: 'b-mba-2', courseId: 'c1000000-0000-0000-0000-000000000007', name: 'General Management'),
      BranchItem(id: 'b-mba-3', courseId: 'c1000000-0000-0000-0000-000000000007', name: 'Operations & Supply Chain'),
    ],
    // PHD
    'c1000000-0000-0000-0000-000000000008': [
      BranchItem(id: 'b-phd-1', courseId: 'c1000000-0000-0000-0000-000000000008', name: 'Engineering & Technology'),
      BranchItem(id: 'b-phd-2', courseId: 'c1000000-0000-0000-0000-000000000008', name: 'Basic & Applied Sciences'),
      BranchItem(id: 'b-phd-3', courseId: 'c1000000-0000-0000-0000-000000000008', name: 'Management & Humanities'),
    ],
    // DIPLOMA
    'c1000000-0000-0000-0000-000000000009': [
      BranchItem(id: 'b-dip-1', courseId: 'c1000000-0000-0000-0000-000000000009', name: 'Associateship in Mining (AISM Mining)', isDiscontinued: true, yearsOfferedApprox: '1926-1960'),
      BranchItem(id: 'b-dip-2', courseId: 'c1000000-0000-0000-0000-000000000009', name: 'Associateship in Geology (AISM Geology)', isDiscontinued: true, yearsOfferedApprox: '1926-1960'),
      BranchItem(id: 'b-dip-3', courseId: 'c1000000-0000-0000-0000-000000000009', name: 'Associateship in Geophysics', isDiscontinued: true, yearsOfferedApprox: '1926-1960'),
      BranchItem(id: 'b-dip-4', courseId: 'c1000000-0000-0000-0000-000000000009', name: 'Fuel Technology', isDiscontinued: true, yearsOfferedApprox: '1950-1980'),
      BranchItem(id: 'b-dip-5', courseId: 'c1000000-0000-0000-0000-000000000009', name: 'Metallurgy', isDiscontinued: true, yearsOfferedApprox: '1950-1985'),
    ],
    'c1000000-0000-0000-0000-000000000010': [],
  };

  final Map<String, List<BranchItem>> _branchesCache = {};
  List<CourseItem>? _coursesCache;

  Future<List<CourseItem>> fetchCourses() async {
    if (_coursesCache != null && _coursesCache!.isNotEmpty) {
      return _coursesCache!;
    }
    try {
      final data = await _client
          .from('courses')
          .select('*')
          .eq('is_active', true)
          .order('sort_order');
      final list = (data as List).map((m) => CourseItem.fromMap(m)).toList();
      if (list.isNotEmpty) {
        _coursesCache = list;
        return list;
      }
    } catch (_) {}
    _coursesCache = officialCourses;
    return officialCourses;
  }

  Future<List<BranchItem>> fetchBranches(String courseId) async {
    if (_branchesCache.containsKey(courseId) &&
        _branchesCache[courseId]!.isNotEmpty) {
      return _branchesCache[courseId]!;
    }

    try {
      final data = await _client
          .from('branches')
          .select('*')
          .eq('course_id', courseId)
          .eq('is_active', true)
          .order('sort_order')
          .order('name');
      final list = (data as List).map((m) => BranchItem.fromMap(m)).toList();
      if (list.isNotEmpty) {
        _branchesCache[courseId] = list;
        return list;
      }
    } catch (_) {}

    // Fallback lookup: by ID first, then by matching course code
    List<BranchItem>? fallback = officialBranches[courseId];
    if (fallback == null || fallback.isEmpty) {
      final course = officialCourses.where((c) => c.id == courseId).firstOrNull;
      if (course != null) {
        fallback = officialBranches[course.id];
      }
    }

    final result = fallback ?? [];
    if (result.isNotEmpty) {
      _branchesCache[courseId] = result;
    }
    return result;
  }

  Future<List<Department>> fetchDepartments() async {
    try {
      final data = await _client.from('departments').select('*').order('name');
      final list = (data as List).map((m) => Department.fromMap(m)).toList();
      if (list.isNotEmpty) return list;
    } catch (_) {}
    return officialDepartments;
  }

  Future<Map<String, dynamic>> getAdmissionNoConfig() async {
    try {
      final data = await _client.from('app_settings').select('*');
      final map = <String, dynamic>{};
      for (final row in data as List) {
        map[row['key']?.toString() ?? ''] = row['value'];
      }
      return map;
    } catch (_) {
      return {
        'admission_no_pattern': r'^[A-Z0-9/-]+$',
        'admission_no_min_len': 4,
        'admission_no_max_len': 20,
      };
    }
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
          'p_admission_no': admissionNo != null && admissionNo.trim().isNotEmpty
              ? Normalizers.normalizeAdmissionNo(admissionNo)
              : null,
          'p_alt_email': null,
          'p_alt_phone': null,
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
          List rows = [];
          try {
            rows = await _client
                .from('profiles')
                .select('id, email')
                .ilike('email', norm)
                .limit(1);
          } catch (_) {}
          if (rows.isNotEmpty) {
            return {
              'available': false,
              'code': 'EMAIL_EXISTS',
              'message':
                  'This email is already registered. Please log in or reset your password.',
            };
          }
        }
        if (phone != null && phone.trim().isNotEmpty) {
          final e164 = Normalizers.normalizePhone(phone);
          List rows = [];
          try {
            rows = await _client
                .from('profiles')
                .select('id, contact_no, email')
                .or('contact_no.eq.$e164,contact_no.eq.${e164.replaceFirst("+91", "")}')
                .limit(1);
          } catch (_) {
            try {
              rows = await _client
                  .from('profiles')
                  .select('id, contact_no, email')
                  .eq('contact_no', e164)
                  .limit(1);
            } catch (_) {}
          }
          if (rows.isNotEmpty) {
            final maskedEmail =
                Normalizers.maskEmail(rows.first['email']?.toString());
            return {
              'available': false,
              'code': 'PHONE_EXISTS',
              'message':
                  'This mobile number is already linked to an alumni account ($maskedEmail). Log in, or use a different number.',
            };
          }
        }
        if (admissionNo != null && admissionNo.trim().isNotEmpty) {
          final norm = Normalizers.normalizeAdmissionNo(admissionNo);
          if (norm != null) {
            List rows = [];
            try {
              rows = await _client
                  .from('profiles')
                  .select('id, admission_no, email, contact_no')
                  .or('admission_no.eq.$norm,admission_no.ilike.$norm')
                  .limit(1);
            } catch (_) {
              try {
                rows = await _client
                    .from('profiles')
                    .select('id, admission_no, email, contact_no')
                    .eq('admission_no', norm)
                    .limit(1);
              } catch (_) {}
            }
            if (rows.isNotEmpty) {
              return {
                'available': false,
                'code': 'ADMISSION_NO_CLAIMED',
                'existing_profile_id': rows.first['id'],
                'message':
                    'This admission number is already registered. If this is you, submit a verification request; if you made a typo, please correct it.',
              };
            }
          }
        }
      } catch (_) {}
    }
    return {'available': true};
  }

  Future<void> submitAdmissionClaim({
    required String admissionNo,
    required String fullName,
    required String email,
    required String phone,
    String? remarks,
  }) async {
    try {
      await _client.from('admission_number_claims').insert({
        'admission_no': Normalizers.normalizeAdmissionNo(admissionNo) ?? admissionNo,
        'claimant_name': fullName.trim(),
        'claimant_email': Normalizers.normalizeEmail(email),
        'claimant_phone': Normalizers.normalizePhone(phone),
        'claimant_remarks': remarks?.trim(),
        'status': 'pending',
      });
    } catch (_) {
      // If table does not exist or fails, silently log
    }
  }

  Future<void> submitAlumniClaim({
    required String admissionNo,
    required String existingProfileId,
    required Map<String, dynamic> claimantDetails,
  }) async {
    try {
      await _client.from('admission_number_claims').insert({
        'admission_no': Normalizers.normalizeAdmissionNo(admissionNo) ?? admissionNo,
        'claimant_name': claimantDetails['claimant_name'],
        'claimant_phone': claimantDetails['claimant_contact'],
        'claimant_email': claimantDetails['claimant_email'],
        'claimant_remarks': claimantDetails['notes'],
        'existing_profile_id': existingProfileId,
        'status': 'pending',
      });
    } catch (_) {}
  }

  /// Authoritative registration conforming to IIT (ISM) Dhanbad duplicate detection & identity rules.
  /// Hard uniqueness enforced on Email, Contact Number, and Admission Number (if provided).
  /// Soft match flags profile with possible_duplicate_of and sets verification_status = 'pending'.
  Future<Map<String, dynamic>> registerAlumni({
    required String fullName,
    required String email,
    required String password,
    required String contactNo,
    String? whatsappNo,
    String? admissionNo,
    String? altEmail,
    String? altPhone,
    String? courseId,
    String? branchId,
    String? courseCustom,
    String? branchCustom,
    String? branchYearsOffered,
    bool isRetired = false,
    int? retirementYear,
    String? departmentId,
    int? batchYear,
    String? currentPosition,
    String? organisation,
    String? addressLine,
    String? city,
    String? state,
    String country = 'India',
    String? pincode,
  }) => registerAlumnus(
    fullName: fullName,
    email: email,
    password: password,
    contactNo: contactNo,
    whatsappNo: whatsappNo,
    admissionNo: admissionNo,
    altEmail: altEmail,
    altPhone: altPhone,
    courseId: courseId,
    branchId: branchId,
    courseCustom: courseCustom,
    branchCustom: branchCustom,
    branchYearsOffered: branchYearsOffered,
    isRetired: isRetired,
    retirementYear: retirementYear,
    departmentId: departmentId,
    batchYear: batchYear,
    currentPosition: currentPosition,
    organisation: organisation,
    addressLine: addressLine,
    city: city,
    state: state,
    country: country,
    pincode: pincode,
  );

  Future<Map<String, dynamic>> registerAlumnus({
    required String fullName,
    required String email,
    required String password,
    required String contactNo,
    String? whatsappNo,
    String? admissionNo,
    String? altEmail,
    String? altPhone,
    String? courseId,
    String? branchId,
    String? courseCustom,
    String? branchCustom,
    String? branchYearsOffered,
    bool isRetired = false,
    int? retirementYear,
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
    final nameClean = Normalizers.normalizeName(fullName);
    final emailNorm = Normalizers.normalizeEmail(email);
    final phoneE164 = Normalizers.normalizePhone(contactNo);
    final admNorm = Normalizers.normalizeAdmissionNo(admissionNo);
    final whatsappClean = whatsappNo != null && whatsappNo.trim().isNotEmpty
        ? Normalizers.normalizePhone(whatsappNo)
        : null;
    final altEmailNorm = altEmail != null && altEmail.trim().isNotEmpty
        ? Normalizers.normalizeEmail(altEmail)
        : null;
    final altPhoneE164 = altPhone != null && altPhone.trim().isNotEmpty
        ? Normalizers.normalizePhone(altPhone)
        : null;

    final payload = {
      'fullName': nameClean,
      'name': nameClean,
      'email': emailNorm,
      'password': password,
      'contactNo': phoneE164,
      'contact_no': phoneE164,
      'whatsappNo': whatsappClean,
      'whatsapp_no': whatsappClean,
      'admissionNo': admNorm,
      'admission_no': admNorm,
      'alt_email': altEmailNorm,
      'alt_phone': altPhoneE164,
      'course_id': courseId,
      'branch_id': branchId,
      'course_custom': courseCustom?.trim(),
      'branch_custom': branchCustom?.trim(),
      'branch_years_offered': branchYearsOffered?.trim(),
      'is_retired': isRetired,
      'retirement_year': retirementYear,
      'departmentId': departmentId,
      'department_id': departmentId,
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

      if (res.statusCode == 404) {
        debugPrint(
          'alumni-register Edge Function returned 404 (Not Deployed). Gracefully falling back to direct Auth signUp.',
        );
      } else {
        dynamic decoded;
        try {
          decoded = jsonDecode(res.body);
        } catch (_) {}

        if (decoded is Map<String, dynamic>) {
          if (decoded['code'] == 'NOT_FOUND') {
            debugPrint(
              'alumni-register returned NOT_FOUND code. Gracefully falling back to direct Auth signUp.',
            );
          } else if (decoded['ok'] == false || res.statusCode >= 400) {
            final msg = (decoded['message'] ?? decoded['error'] ?? '').toString();
            if (res.statusCode >= 500 ||
                msg.toLowerCase().contains('schema cache') ||
                msg.toLowerCase().contains('column') ||
                decoded['code'] == 'PROFILE_CREATION_FAILED' ||
                decoded['code'] == 'SERVER_ERROR') {
              debugPrint(
                'alumni-register Edge Function returned server/schema error: $msg. Gracefully falling back to direct Auth signUp.',
              );
            } else {
              throw RegistrationException(
                code: decoded['code']?.toString() ?? 'SERVER_ERROR',
                field: decoded['field']?.toString(),
                message: msg.isNotEmpty ? msg : 'Registration error',
                hint: decoded['hint'] is Map
                    ? Map<String, dynamic>.from(decoded['hint'])
                    : null,
                existingProfileId: decoded['existingProfileId']?.toString(),
              );
            }
          } else {
            return decoded;
          }
        }
      }
    } on RegistrationException {
      rethrow;
    } catch (e) {
      debugPrint(
        'alumni-register Edge Function network exception: $e. Gracefully falling back to direct Auth signUp.',
      );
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

    AuthResponse? authRes;
    try {
      authRes = await _client.auth.signUp(
        email: emailNorm,
        password: password,
        data: {
          'full_name': nameClean,
          'contact_no': phoneE164,
          'admission_no': admNorm,
          'role': 'alumni',
        },
      );
    } on AuthException catch (ae) {
      if (ae.message.toLowerCase().contains('already registered') ||
          ae.statusCode == '422') {
        throw RegistrationException(
          code: 'EMAIL_EXISTS',
          field: 'email',
          message:
              'This email is already registered. Please log in or reset your password.',
        );
      }
      throw RegistrationException(
        code: 'AUTH_ERROR',
        message: ae.message.toLowerCase().contains('network') ||
                ae.message.toLowerCase().contains('failed host lookup')
            ? 'Service temporarily unavailable. Please try again later.'
            : ae.message,
      );
    } catch (e) {
      throw RegistrationException(
        code: 'UNAVAILABLE',
        message: 'Service temporarily unavailable. Please try again later.',
      );
    }

    if (authRes.user == null) {
      throw RegistrationException(
        code: 'AUTH_ERROR',
        message: 'Could not create account with provided credentials.',
      );
    }

    final userId = authRes.user!.id;

    final profileData = <String, dynamic>{
      'id': userId,
      'full_name': nameClean,
      'email': emailNorm,
      'contact_no': phoneE164,
      'whatsapp_no': whatsappClean,
      'admission_no': ?admNorm,
      'course_id': ?courseId,
      'branch_id': ?branchId,
      'department_id': ?departmentId,
      'batch_year': ?batchYear,
      if (currentPosition != null && currentPosition.trim().isNotEmpty)
        'current_position': currentPosition.trim(),
      if (organisation != null && organisation.trim().isNotEmpty)
        'organisation': organisation.trim(),
      if (addressLine != null && addressLine.trim().isNotEmpty)
        'address_line': addressLine.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (state != null && state.trim().isNotEmpty) 'state': state.trim(),
      'country': country,
      if (pincode != null && pincode.trim().isNotEmpty)
        'pincode': pincode.trim(),
      'role': 'alumni',
      'verification_status': 'pending',
      'alt_email': ?altEmailNorm,
      'alternate_email': ?altEmailNorm,
      'alt_phone': ?altPhoneE164,
      'alternate_phone': ?altPhoneE164,
      'alt_phone_e164': ?altPhoneE164,
      if (courseCustom != null && courseCustom.trim().isNotEmpty)
        'course_custom': courseCustom.trim(),
      if (branchCustom != null && branchCustom.trim().isNotEmpty)
        'branch_custom': branchCustom.trim(),
      if (branchYearsOffered != null && branchYearsOffered.trim().isNotEmpty)
        'branch_years_offered': branchYearsOffered.trim(),
      if (branchCustom != null || courseCustom != null)
        'branch_review_status': 'pending',
      if (isRetired) 'is_retired': true,
      if (isRetired && retirementYear != null)
        'retirement_year': retirementYear,
      if (isRetired && currentPosition != null && currentPosition.trim().isNotEmpty)
        'previous_designation': currentPosition.trim(),
      if (isRetired && organisation != null && organisation.trim().isNotEmpty)
        'previous_organisation': organisation.trim(),
      'possible_duplicate_of': ?possibleDuplicateOf,
      if (duplicateReviewStatus != 'none')
        'duplicate_review_status': duplicateReviewStatus,
    };

    bool inserted = false;
    int maxAttempts = profileData.length;
    while (!inserted && maxAttempts > 0) {
      maxAttempts--;
      try {
        await _client
            .from('profiles')
            .insert(Map<String, dynamic>.from(profileData));
        inserted = true;
      } on PostgrestException catch (pe) {
        // Automatically detect and strip missing columns from schema cache
        final match = RegExp(r"'([^']+)' column", caseSensitive: false)
                .firstMatch(pe.message) ??
            RegExp(r"column '([^']+)'", caseSensitive: false)
                .firstMatch(pe.message) ??
            RegExp(r"column ([a-zA-Z0-9_]+) does not exist",
                    caseSensitive: false)
                .firstMatch(pe.message);
        final missingCol = match?.group(1);
        if (missingCol != null && profileData.containsKey(missingCol)) {
          debugPrint(
            'profiles schema cache missing column: $missingCol. Stripping and retrying...',
          );
          profileData.remove(missingCol);
          continue;
        }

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
          } else if (pe.message.contains('profiles_pkey') ||
              pe.message.contains('id')) {
            // Already inserted
            inserted = true;
            break;
          }
        }
        throw RegistrationException(
          code: 'DATABASE_ERROR',
          message: pe.message.toLowerCase().contains('connection')
              ? 'Service temporarily unavailable. Please try again later.'
              : pe.message,
        );
      } catch (err) {
        if (err is RegistrationException) rethrow;
        throw RegistrationException(
          code: 'UNAVAILABLE',
          message: 'Service temporarily unavailable. Please try again later.',
        );
      }
    }

    return {
      'ok': true,
      'userId': userId,
      'verificationStatus': 'pending',
      'possibleDuplicateOf': possibleDuplicateOf,
      'isSoftDuplicate': possibleDuplicateOf != null,
      'message': possibleDuplicateOf != null
          ? 'Your registration has been submitted and is currently under review.'
          : 'Registration successful! Your alumni profile has been submitted for verification.',
    };
  }
}
