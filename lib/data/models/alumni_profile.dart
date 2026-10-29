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

class AlumniProfile {
  final String id;
  final String fullName;
  final String email;
  final String? admissionNo;
  final String? contactNo;
  final String? whatsappNo;
  final String? departmentId;
  final String? departmentName;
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

  const AlumniProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.admissionNo,
    this.contactNo,
    this.whatsappNo,
    this.departmentId,
    this.departmentName,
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
  });

  bool get isVerified => verificationStatus == 'verified';

  factory AlumniProfile.fromMap(Map<String, dynamic> m) => AlumniProfile(
    id: m['id'] as String,
    fullName: m['full_name'] as String,
    email: m['email'] as String,
    admissionNo: m['admission_no'] as String?,
    contactNo: m['contact_no'] as String?,
    whatsappNo: m['whatsapp_no'] as String?,
    departmentId: m['department_id'] as String?,
    departmentName: m['departments'] != null
        ? m['departments']['name'] as String?
        : null,
    batchYear: m['batch_year'] as int?,
    currentPosition: m['current_position'] as String?,
    organisation: m['organisation'] as String?,
    addressLine: m['address_line'] as String?,
    city: m['city'] as String?,
    state: m['state'] as String?,
    country: m['country'] as String? ?? 'India',
    pincode: m['pincode'] as String?,
    photoUrl: m['photo_url'] as String?,
    verificationStatus: m['verification_status'] as String? ?? 'pending',
    isActive: m['is_active'] as bool? ?? true,
  );
}
