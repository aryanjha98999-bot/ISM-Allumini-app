class Department {
  final String id;
  final String name;
  final String code;

  const Department({required this.id, required this.name, required this.code});

  factory Department.fromMap(Map<String, dynamic> m) => Department(
    id: m['id'] as String,
    name: m['name'] as String,
    code: m['code'] as String,
  );
}

class CourseItem {
  final String id;
  final String name;
  final String code;
  final int sortOrder;

  const CourseItem({
    required this.id,
    required this.name,
    required this.code,
    this.sortOrder = 0,
  });

  factory CourseItem.fromMap(Map<String, dynamic> m) => CourseItem(
    id: m['id'].toString(),
    name: m['name'] as String,
    code: m['code'] as String,
    sortOrder: m['sort_order'] as int? ?? 0,
  );
}

class BranchItem {
  final String id;
  final String courseId;
  final String name;
  final bool isDiscontinued;
  final String? yearsOfferedApprox;
  final String source; // 'official' | 'user_submitted'

  const BranchItem({
    required this.id,
    required this.courseId,
    required this.name,
    this.isDiscontinued = false,
    this.yearsOfferedApprox,
    this.source = 'official',
  });

  factory BranchItem.fromMap(Map<String, dynamic> m) => BranchItem(
    id: m['id'].toString(),
    courseId: m['course_id'].toString(),
    name: m['name'] as String,
    isDiscontinued: m['is_discontinued'] as bool? ?? false,
    yearsOfferedApprox: m['years_offered_approx'] as String?,
    source: m['source'] as String? ?? 'official',
  );
}

class AlumniProfile {
  final String id;
  final String fullName;
  final String email;
  final String? admissionNo;
  final String? contactNo;
  final String? whatsappNo;
  final String? departmentId;
  final String? departmentName;
  final String? courseId;
  final String? courseName;
  final String? courseCustom;
  final String? branchId;
  final String? branchName;
  final String? branchCustom;
  final String? branchYearsOffered;
  final String branchReviewStatus; // 'none', 'pending', 'approved', 'rejected'
  final String? altEmail;
  final String? altPhone;
  final bool altEmailVerified;
  final bool isRetired;
  final int? retirementYear;
  final int? batchYear;
  final String? currentPosition;
  final String? organisation;
  final String? addressLine;
  final String? city;
  final String? state;
  final String country;
  final String? pincode;
  final String? photoUrl;
  final String verificationStatus; // 'pending', 'verified', 'rejected'
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? consentAt;

  const AlumniProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.admissionNo,
    this.contactNo,
    this.whatsappNo,
    this.departmentId,
    this.departmentName,
    this.courseId,
    this.courseName,
    this.courseCustom,
    this.branchId,
    this.branchName,
    this.branchCustom,
    this.branchYearsOffered,
    this.branchReviewStatus = 'none',
    this.altEmail,
    this.altPhone,
    this.altEmailVerified = false,
    this.isRetired = false,
    this.retirementYear,
    this.batchYear,
    this.currentPosition,
    this.organisation,
    this.addressLine,
    this.city,
    this.state,
    this.country = 'India',
    this.pincode,
    this.photoUrl,
    this.verificationStatus = 'pending',
    this.isActive = true,
    this.createdAt,
    this.consentAt,
  });

  bool get isVerified => verificationStatus == 'verified';

  String get degreeDisplay {
    final c = courseCustom ?? courseName ?? (courseId != null ? 'Course' : '');
    final b = branchCustom != null
        ? '$branchCustom (as entered)'
        : branchName ?? (departmentName ?? '');
    final y = batchYear != null ? batchYear.toString() : '';

    final parts = [if (c.isNotEmpty) c, if (b.isNotEmpty) b, if (y.isNotEmpty) y];
    return parts.isNotEmpty ? parts.join(' · ') : 'IIT (ISM) Dhanbad';
  }

  String get designationDisplay {
    if (isRetired) {
      final pos = currentPosition?.isNotEmpty == true ? currentPosition! : 'Officer';
      final org = organisation?.isNotEmpty == true ? organisation! : 'Former Organisation';
      final retd = retirementYear != null ? ' (Retd. $retirementYear)' : ' (Retd.)';
      return 'Former $pos, $org$retd';
    }
    final pos = currentPosition?.isNotEmpty == true ? currentPosition! : 'Alumnus';
    final org = organisation?.isNotEmpty == true ? organisation! : 'IIT (ISM) Dhanbad';
    return '$pos, $org';
  }

  String get displayDesignation => currentPosition?.isNotEmpty == true ? currentPosition! : (isRetired ? 'Retired Alumnus' : 'Alumnus');
  String get displayOrganisation => organisation?.isNotEmpty == true ? organisation! : 'IIT (ISM) Dhanbad';

  factory AlumniProfile.fromMap(Map<String, dynamic> m) {
    return AlumniProfile(
      id: m['id'] as String,
      fullName: m['full_name'] as String? ?? 'Alumnus',
      email: m['email'] as String? ?? '',
      admissionNo: m['admission_no'] as String?,
      contactNo: m['contact_no'] as String?,
      whatsappNo: m['whatsapp_no'] as String?,
      departmentId: m['department_id'] as String?,
      departmentName: m['departments'] != null
          ? m['departments']['name'] as String?
          : null,
      courseId: m['course_id']?.toString(),
      courseName: m['course_name'] as String? ??
          m['course'] as String? ??
          (m['courses'] is Map ? m['courses']['name'] as String? : null),
      courseCustom: m['course_custom'] as String?,
      branchId: m['branch_id']?.toString(),
      branchName: m['branch_name'] as String? ??
          m['branch'] as String? ??
          (m['branches'] is Map ? m['branches']['name'] as String? : null),
      branchCustom: m['branch_custom'] as String?,
      branchYearsOffered: m['branch_years_offered'] as String?,
      branchReviewStatus: m['branch_review_status'] as String? ?? 'none',
      altEmail: (m['alt_email'] ?? m['alternate_email']) as String?,
      altPhone: (m['alt_phone'] ?? m['alternate_phone'] ?? m['alt_phone_e164']) as String?,
      altEmailVerified: m['alt_email_verified'] as bool? ?? false,
      isRetired: m['is_retired'] as bool? ?? false,
      retirementYear: m['retirement_year'] as int?,
      batchYear: m['batch_year'] as int?,
      currentPosition: (m['current_position'] ?? m['previous_designation']) as String?,
      organisation: (m['organisation'] ?? m['previous_organisation']) as String?,
      addressLine: m['address_line'] as String?,
      city: m['city'] as String?,
      state: m['state'] as String?,
      country: m['country'] as String? ?? 'India',
      pincode: m['pincode'] as String?,
      photoUrl: m['photo_url'] as String?,
      verificationStatus: m['verification_status'] as String? ?? 'pending',
      isActive: m['is_active'] as bool? ?? true,
      createdAt: m['created_at'] != null ? DateTime.tryParse(m['created_at'].toString()) : null,
      consentAt: m['consent_at'] != null ? DateTime.tryParse(m['consent_at'].toString()) : null,
    );
  }
}
