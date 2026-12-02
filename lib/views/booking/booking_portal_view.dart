import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/verification_guard.dart';
import '../../core/providers.dart';
import '../../data/models/booking.dart';
import '../../data/models/alumni_profile.dart';
import '../../data/services/receipt_pdf_service.dart';
import '../../core/utils/formatters.dart';

class BookingPortalView extends ConsumerStatefulWidget {
  const BookingPortalView({super.key});

  @override
  ConsumerState<BookingPortalView> createState() => _BookingPortalViewState();
}

class _BookingPortalViewState extends ConsumerState<BookingPortalView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Stepper state: 1 = Details, 2 = Bill Settled By, 3 = Indenter, 4 = Rules, 5 = Review
  int _bookingStep = 1;

  // Section 1: Facility & Booking Details
  String _facilityType = 'edc'; // 'edc' or 'sah'
  String _roomType = 'standard'; // 'standard' (Rs 1000) or 'suite' (Rs 1500)
  DateTime _arrival = DateTime.now().add(const Duration(days: 2));
  DateTime _departure = DateTime.now().add(const Duration(days: 4));
  final TimeOfDay _arrivalTime = const TimeOfDay(hour: 12, minute: 0);
  final TimeOfDay _departureTime = const TimeOfDay(hour: 10, minute: 0);
  int _rooms = 1;
  int _persons = 1;
  int _personsFood = 0;
  String _nationality = 'Indian'; // 'Indian' or 'Foreigner'
  String _bookedForType = 'myself'; // 'myself' or 'someone_else'

  // Item 6: Single Canonical Purpose
  String _purpose = 'reunion';
  final _purposeCustomController = TextEditingController();

  // Guest details (when booked for someone else)
  final _guestNameController = TextEditingController();
  final _guestEmailController = TextEditingController();
  final _guestPhoneController = TextEditingController();
  String _guestRelationship = 'Spouse';
  final _guestAgeController = TextEditingController(text: '30');
  String _guestGender = 'Male';

  // Item 7: Guest ID Proof (strictly Aadhaar, Passport, Driving Licence, Voter ID, PAN - NO Others)
  String _guestIdType = 'Aadhaar';
  final _guestIdNumberController = TextEditingController();
  final _notesController = TextEditingController();

  // Section 2: Bill Settled By
  String _lodgingBilledTo = 'visitor'; // 'visitor', 'indenter', 'department', 'institute', 'project_coordinator'
  String _foodBilledTo = 'visitor';
  final _projectNumberController = TextEditingController();

  // Section 3: Indenter Details
  bool _indenterUndertakingAccepted = true;

  // Section 4: Rules / Undertakings
  bool _ruleTimingAccepted = false;
  bool _ruleCancellationAccepted = false;
  bool _rulePhotoIdAccepted = false;
  bool _ruleProhibitionAccepted = false;
  bool _ruleFinancialAccepted = false;

  bool get _allRulesAccepted =>
      _ruleTimingAccepted &&
      _ruleCancellationAccepted &&
      _rulePhotoIdAccepted &&
      _ruleProhibitionAccepted &&
      _ruleFinancialAccepted;

  TariffEstimate? _estimate;
  bool _calculating = false;
  bool _submitting = false;

  bool get _hasUnsavedInput =>
      _notesController.text.trim().isNotEmpty ||
      _guestNameController.text.trim().isNotEmpty ||
      _purposeCustomController.text.trim().isNotEmpty ||
      _projectNumberController.text.trim().isNotEmpty ||
      _rooms != 1 ||
      _persons != 1 ||
      _roomType != 'standard' ||
      _facilityType != 'edc' ||
      _bookedForType != 'myself';

  final List<Map<String, String>> _purposeOptions = [
    {'value': 'reunion', 'label': 'Centenary Reunion / Batch Meet'},
    {'value': 'convocation', 'label': 'Convocation / Guest Lecture'},
    {'value': 'alumni_meet', 'label': 'Alumni Chapter Meet / Seminar'},
    {'value': 'official', 'label': 'Official Institute / Department Visit'},
    {'value': 'personal', 'label': 'Personal Visit to Dhanbad / Campus'},
    {'value': 'medical', 'label': 'Medical Consultation / Hospital Visit'},
    {'value': 'academic', 'label': 'Academic & Research Collaboration'},
    {'value': 'other', 'label': 'Other (specify custom cause)'},
  ];

  final List<String> _idProofTypes = [
    'Aadhaar',
    'Passport',
    'Driving Licence',
    'Voter ID',
    'PAN Card',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _recalculateTariff();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _notesController.dispose();
    _guestNameController.dispose();
    _guestEmailController.dispose();
    _guestPhoneController.dispose();
    _purposeCustomController.dispose();
    _guestAgeController.dispose();
    _guestIdNumberController.dispose();
    _projectNumberController.dispose();
    super.dispose();
  }

  void _selectAllRules(bool select) {
    setState(() {
      _ruleTimingAccepted = select;
      _ruleCancellationAccepted = select;
      _rulePhotoIdAccepted = select;
      _ruleProhibitionAccepted = select;
      _ruleFinancialAccepted = select;
    });
  }

  Future<void> _handleBack() async {
    if (_tabController.index == 1) {
      setState(() => _tabController.index = 0);
      return;
    }

    if (_bookingStep > 1) {
      setState(() => _bookingStep--);
      return;
    }

    if (_hasUnsavedInput) {
      final shouldDiscard = await _showDiscardDialog();
      if (!shouldDiscard) return;
    }

    ref.read(navigationProvider.notifier).switchTab(0);
    if (mounted) {
      context.go('/home');
    }
  }

  Future<bool> _showDiscardDialog() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.ivory,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Discard Requisition?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.deepNavy,
          ),
        ),
        content: const Text(
          'You have unsaved booking details. Do you want to discard them and return to Home?',
          style: TextStyle(fontSize: 13, color: AppColors.charcoal),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.deepNavy,
              side: const BorderSide(color: AppColors.deepNavy),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.heritageGold,
              foregroundColor: AppColors.deepNavy,
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Editing'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Future<void> _recalculateTariff() async {
    setState(() => _calculating = true);
    try {
      final repo = ref.read(bookingRepoProvider);
      final est = await repo.calculateTariff(
        roomType: _roomType,
        numRooms: _rooms,
        arrivalAt: _arrival,
        departureAt: _departure,
      );
      if (mounted) setState(() => _estimate = est);
    } catch (_) {
      final days = _departure.difference(_arrival).inDays.clamp(1, 999);
      final rate = _roomType == 'suite' ? 1500 : 1000;
      final sub = rate * days * _rooms;
      final gst = (sub * 0.12).round();
      if (mounted) {
        setState(() {
          _estimate = TariffEstimate(
            days: days,
            rooms: _rooms,
            unitRate: rate,
            subtotal: sub,
            gstPercent: 12,
            gst: gst,
            total: sub + gst,
            note: days > 3 ? 'Stays exceeding 3 days require approval' : null,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  String _getCanonicalPurposeLabel() {
    if (_purpose == 'other') {
      final custom = _purposeCustomController.text.trim();
      return custom.isNotEmpty ? custom : 'Other (as specified)';
    }
    final match = _purposeOptions.firstWhere(
      (o) => o['value'] == _purpose,
      orElse: () => {'label': _purpose},
    );
    return match['label']!;
  }

  Future<void> _submitBooking() async {
    // Verification Gate
    if (!VerificationGuard.check(context, ref)) {
      return;
    }

    final diff = _arrival.difference(DateTime.now());
    if (diff.inHours < 24) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Requisitions require at least 24 hours advance notice.'),
        ),
      );
      return;
    }

    if (!_allRulesAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Please accept all institutional rules and undertakings.'),
        ),
      );
      return;
    }

    AlumniProfile? profile;
    try {
      profile = await ref.read(alumniProfileProvider.future);
    } catch (_) {}

    final user = ref.read(supabaseClientProvider).auth.currentUser;
    final meta = user?.userMetadata ?? {};
    final visitorName =
        profile?.fullName ?? meta['full_name'] as String? ?? 'Alumnus';
    final visitorEmail = profile?.email ?? user?.email ?? 'alumni@iitism.ac.in';
    final visitorMobile =
        profile?.contactNo ?? meta['contact_no'] as String? ?? '9876543210';
    final visitorAddress =
        profile?.addressLine ??
        meta['address_line'] as String? ??
        'IIT (ISM) Campus';

    setState(() => _submitting = true);

    try {
      final repo = ref.read(bookingRepoProvider);
      final canonicalPurpose = _getCanonicalPurposeLabel();

      final b = await repo.createBooking(
        visitorName: visitorName,
        mobile: visitorMobile,
        email: visitorEmail,
        address: visitorAddress,
        purpose: _purpose == 'official' ? 'official' : 'personal',
        purposeCustom: _purpose == 'other' ? _purposeCustomController.text.trim() : canonicalPurpose,
        personsLodging: _persons,
        personsFood: _personsFood,
        numRooms: _rooms,
        roomType: _roomType,
        arrivalAt: _arrival,
        departureAt: _departure,
        facilityType: _facilityType,
        bookedForType: _bookedForType,
        nationality: _nationality,
        lodgingBilledTo: _lodgingBilledTo,
        foodBilledTo: _foodBilledTo,
        projectNumber: _projectNumberController.text.trim(),
        indenterDesignation: profile?.displayDesignation,
        indenterDepartment: profile?.displayOrganisation,
        indenterPhone: visitorMobile,
        indenterEmail: visitorEmail,
        guestName: _bookedForType == 'someone_else' ? _guestNameController.text.trim() : null,
        guestEmail: _bookedForType == 'someone_else' ? _guestEmailController.text.trim().toLowerCase() : null,
        guestPhone: _bookedForType == 'someone_else' ? _guestPhoneController.text.trim() : null,
        guestRelationship: _bookedForType == 'someone_else' ? _guestRelationship : null,
        bookingCause: canonicalPurpose,
        guestIdType: _bookedForType == 'someone_else' ? _guestIdType : null,
        guestIdNumber: _bookedForType == 'someone_else' ? _guestIdNumberController.text.trim() : null,
        notes: _notesController.text.trim(),
      );

      ref.invalidate(myBookingsProvider);
      ref.invalidate(myActivitiesProvider);

      if (mounted) {
        setState(() {
          _bookingStep = 1;
          _notesController.clear();
          _guestNameController.clear();
          _guestEmailController.clear();
          _guestPhoneController.clear();
          _purposeCustomController.clear();
          _guestIdNumberController.clear();
          _projectNumberController.clear();
          _selectAllRules(false);
        });
        _showBookingSuccessModal(b);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Submission error: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showBookingSuccessModal(BookingRequest booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Color(0x300B1F3A),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.tint(AppColors.success, 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.success, width: 1.5),
              ),
              child: const Icon(
                Icons.check_circle,
                color: AppColors.success,
                size: 38,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Requisition Submitted Successfully',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: AppColors.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Reference ID: ${booking.reference}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: AppColors.heritageGold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF7F0),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: [
                  const _ModalTimelineItem(
                    step: '1',
                    title: 'Requisition Logged',
                    subtitle: 'Category C Alumni Tariff applied automatically',
                    isActive: true,
                    isDone: true,
                  ),
                  const SizedBox(height: 10),
                  _ModalTimelineItem(
                    step: '2',
                    title: 'Desk Review & Office Allotment',
                    subtitle: booking.isSah
                        ? 'Prof-in-Charge / Dean (CEP) review & room assignment'
                        : 'EDC Office / Dean (Admin) review & room assignment',
                    isActive: true,
                    isDone: false,
                  ),
                  const SizedBox(height: 10),
                  const _ModalTimelineItem(
                    step: '3',
                    title: 'Digital Arrival Pass',
                    subtitle: 'Official confirmation PDF ready in "My Bookings"',
                    isActive: false,
                    isDone: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.deepNavy),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.picture_as_pdf, size: 18),
                    label: const Text('Download PDF'),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await ReceiptPdfService.downloadAndShare(booking);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.deepNavy,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() => _tabController.index = 1);
                    },
                    child: const Text('View My Bookings'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: Text(_facilityType == 'sah' ? 'Senior Academic Hostel (SAH)' : 'Guest House (EDC)'),
          backgroundColor: Colors.white,
          foregroundColor: AppColors.deepNavy,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.heritageGold,
            indicatorWeight: 3,
            labelColor: AppColors.deepNavy,
            unselectedLabelColor: AppColors.muted,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            tabs: const [
              Tab(icon: Icon(Icons.meeting_room, size: 20), text: 'New Requisition'),
              Tab(icon: Icon(Icons.history, size: 20), text: 'My Bookings'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildStepperBody(),
            _buildMyBookingsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperBody() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      children: [
        // Category C Alumni Privileged Tariff Banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0A2242), Color(0xFF143868)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.heritageGold.withAlpha(160)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.heritageGold.withAlpha(40),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.heritageGold, width: 1.2),
                ),
                child: const Icon(
                  Icons.workspace_premium,
                  color: AppColors.softGold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category C Alumni Tariff Privileges',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Standard: ₹1,000/day · Suite: ₹1,500/day (+12% GST). Official Centennial rates.',
                      style: TextStyle(
                        color: Color(0xFFDFD5BE),
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Stepper Progress Header (5 Steps)
        _buildStepIndicator(),
        const SizedBox(height: 14),

        // Step views
        if (_bookingStep == 1) _buildStep1VisitorAndBooking(),
        if (_bookingStep == 2) _buildStep2BillSettlement(),
        if (_bookingStep == 3) _buildStep3IndenterDetails(),
        if (_bookingStep == 4) _buildStep4RulesAndUndertakings(),
        if (_bookingStep == 5) _buildStep5ReviewAndSubmit(),
      ],
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepIndicatorPill(step: '1', title: 'Details', isActive: _bookingStep == 1, isCompleted: _bookingStep > 1),
          _stepLine(_bookingStep > 1),
          _StepIndicatorPill(step: '2', title: 'Billing', isActive: _bookingStep == 2, isCompleted: _bookingStep > 2),
          _stepLine(_bookingStep > 2),
          _StepIndicatorPill(step: '3', title: 'Indenter', isActive: _bookingStep == 3, isCompleted: _bookingStep > 3),
          _stepLine(_bookingStep > 3),
          _StepIndicatorPill(step: '4', title: 'Rules', isActive: _bookingStep == 4, isCompleted: _bookingStep > 4),
          _stepLine(_bookingStep > 4),
          _StepIndicatorPill(step: '5', title: 'Review', isActive: _bookingStep == 5, isCompleted: false),
        ],
      ),
    );
  }

  Widget _stepLine(bool done) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: done ? AppColors.heritageGold : AppColors.line,
      ),
    );
  }

  // STEP 1: VISITOR & BOOKING DETAILS
  Widget _buildStep1VisitorAndBooking() {
    final isSah = _facilityType == 'sah';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Section 1: Visitor & Booking Details',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 8),

        // Facility Selection
        Row(
          children: [
            Expanded(
              child: _FacilitySelectionCard(
                title: 'Executive Development Centre',
                code: 'EDC',
                subtitle: '24-hr cycle check-in/out · 24h advance notice',
                icon: Icons.hotel,
                isSelected: _facilityType == 'edc',
                onTap: () {
                  setState(() => _facilityType = 'edc');
                  _recalculateTariff();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FacilitySelectionCard(
                title: 'Senior Academic Hostel',
                code: 'SAH',
                subtitle: '12 PM check-in / 10 AM out · 24 working hrs notice',
                icon: Icons.domain,
                isSelected: _facilityType == 'sah',
                onTap: () {
                  setState(() => _facilityType = 'sah');
                  _recalculateTariff();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Facility Timing Notice Box
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSah ? const Color(0xFFFBF8F0) : const Color(0xFFF2F6FA),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSah ? AppColors.heritageGold.withAlpha(120) : AppColors.deepNavy.withAlpha(50),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.schedule,
                size: 18,
                color: isSah ? const Color(0xFF8E6A1B) : AppColors.deepNavy,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSah
                      ? 'SAH Policy: Check-in at 12:00 PM, Check-out by 10:00 AM. Requires ≥24 working hours notice. Approval: Dean (CEP).'
                      : 'EDC Policy: 24-Hour rolling cycle from check-in time. Requires ≥24 hours advance notice. Approval: Dean (Admin).',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Room Type
        const Text(
          'Room Preference',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepNavy),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _RoomSelectionCard(
                title: 'Standard Room',
                subtitle: 'AC, work desk, en-suite bathroom',
                priceText: '₹1,000 / day (+GST)',
                icon: Icons.single_bed,
                isSelected: _roomType == 'standard',
                onTap: () {
                  setState(() => _roomType = 'standard');
                  _recalculateTariff();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _RoomSelectionCard(
                title: 'Suite Room',
                subtitle: 'King bed, lounge (Requires Director approval)',
                priceText: '₹1,500 / day (+GST)',
                icon: Icons.king_bed,
                isSelected: _roomType == 'suite',
                onTap: () {
                  setState(() => _roomType = 'suite');
                  _recalculateTariff();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Dates & Duration
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.calendar_month, color: AppColors.heritageGold, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Dates & Check-in / Check-out',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.deepNavy),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateSelectorTile(
                      label: 'Arrival (Check-in)',
                      date: _arrival,
                      time: isSah ? '12:00 PM' : '${_arrivalTime.hour}:${_arrivalTime.minute.toString().padLeft(2, '0')}',
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _arrival,
                          firstDate: DateTime.now().add(const Duration(hours: 24)),
                          lastDate: DateTime.now().add(const Duration(days: 180)),
                        );
                        if (d != null) {
                          setState(() {
                            _arrival = d;
                            if (_departure.isBefore(_arrival)) {
                              _departure = _arrival.add(const Duration(days: 1));
                            }
                          });
                          _recalculateTariff();
                        }
                      },
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F4EA),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.heritageGold.withAlpha(120)),
                    ),
                    child: Text(
                      '${_departure.difference(_arrival).inDays} Nights',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.deepNavy),
                    ),
                  ),
                  Expanded(
                    child: _DateSelectorTile(
                      label: 'Departure (Check-out)',
                      date: _departure,
                      time: isSah ? '10:00 AM' : '${_departureTime.hour}:${_departureTime.minute.toString().padLeft(2, '0')}',
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _departure,
                          firstDate: _arrival.add(const Duration(days: 1)),
                          lastDate: DateTime.now().add(const Duration(days: 180)),
                        );
                        if (d != null) {
                          setState(() => _departure = d);
                          _recalculateTariff();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Rooms, Guests, Purpose, Nationality
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _rooms,
                      decoration: const InputDecoration(labelText: 'No. of Rooms *'),
                      items: [1, 2, 3, 4, 5].map((n) => DropdownMenuItem(value: n, child: Text('$n Room(s)'))).toList(),
                      onChanged: (v) {
                        setState(() => _rooms = v ?? 1);
                        _recalculateTariff();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _persons,
                      decoration: const InputDecoration(labelText: 'Persons Lodging *'),
                      items: [1, 2, 3, 4, 5, 6, 7, 8].map((n) => DropdownMenuItem(value: n, child: Text('$n Person(s)'))).toList(),
                      onChanged: (v) => setState(() => _persons = v ?? 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _nationality,
                      decoration: const InputDecoration(labelText: 'Visitor Nationality *'),
                      items: const [
                        DropdownMenuItem(value: 'Indian', child: Text('Indian')),
                        DropdownMenuItem(value: 'Foreigner', child: Text('Foreign National')),
                      ],
                      onChanged: (v) => setState(() => _nationality = v ?? 'Indian'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _personsFood,
                      decoration: const InputDecoration(labelText: 'Persons for Food'),
                      items: [0, 1, 2, 3, 4, 5, 6].map((n) => DropdownMenuItem(value: n, child: Text('$n Person(s)'))).toList(),
                      onChanged: (v) => setState(() => _personsFood = v ?? 0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Item 6: Single Purpose of Visit
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _purpose,
                decoration: const InputDecoration(
                  labelText: 'Purpose of Visit (Canonical) *',
                ),
                items: _purposeOptions.map((o) => DropdownMenuItem(value: o['value'], child: Text(o['label']!))).toList(),
                onChanged: (v) => setState(() => _purpose = v ?? 'reunion'),
              ),
              if (_purpose == 'other') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _purposeCustomController,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Specify Custom Purpose / Cause *',
                    hintText: 'Enter specific purpose (3 to 200 characters)',
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Who is this booking for? (Myself vs Someone else)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Requisition Beneficiary',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepNavy),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('For Myself (Alumnus)'),
                      selected: _bookedForType == 'myself',
                      selectedColor: AppColors.deepNavy,
                      labelStyle: TextStyle(
                        color: _bookedForType == 'myself' ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => _bookedForType = 'myself'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('For Someone Else / Guest'),
                      selected: _bookedForType == 'someone_else',
                      selectedColor: AppColors.deepNavy,
                      labelStyle: TextStyle(
                        color: _bookedForType == 'someone_else' ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => setState(() => _bookedForType = 'someone_else'),
                    ),
                  ),
                ],
              ),
              if (_bookedForType == 'someone_else') ...[
                const SizedBox(height: 14),
                const Text(
                  'Guest Identification Details',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.deepNavy),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _guestNameController,
                  decoration: const InputDecoration(
                    labelText: 'Guest Full Name *',
                    hintText: 'e.g. Ramesh Kumar',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _guestEmailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Guest Email ID *',
                          hintText: 'guest@example.com',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _guestPhoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Guest Mobile *',
                          hintText: '10-digit number',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _guestRelationship,
                        decoration: const InputDecoration(labelText: 'Relationship *'),
                        items: const [
                          DropdownMenuItem(value: 'Spouse', child: Text('Spouse')),
                          DropdownMenuItem(value: 'Child', child: Text('Child')),
                          DropdownMenuItem(value: 'Parent', child: Text('Parent')),
                          DropdownMenuItem(value: 'Sibling', child: Text('Sibling')),
                          DropdownMenuItem(value: 'Colleague', child: Text('Colleague')),
                          DropdownMenuItem(value: 'Friend', child: Text('Friend')),
                          DropdownMenuItem(value: 'Family Member', child: Text('Family Member')),
                          DropdownMenuItem(value: 'Other', child: Text('Other')),
                        ],
                        onChanged: (v) => setState(() => _guestRelationship = v ?? 'Other'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _guestGender,
                        decoration: const InputDecoration(labelText: 'Gender'),
                        items: const [
                          DropdownMenuItem(value: 'Male', child: Text('Male')),
                          DropdownMenuItem(value: 'Female', child: Text('Female')),
                          DropdownMenuItem(value: 'Other', child: Text('Other')),
                        ],
                        onChanged: (v) => setState(() => _guestGender = v ?? 'Male'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Item 7: ID Proof Type (NO "Others")
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _guestIdType,
                        decoration: const InputDecoration(
                          labelText: 'Government ID Proof Type *',
                        ),
                        items: _idProofTypes
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) => setState(() => _guestIdType = v ?? 'Aadhaar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _guestIdNumberController,
                        decoration: InputDecoration(
                          labelText: '$_guestIdType Number *',
                          hintText: 'Enter ID number',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Navigation to Step 2
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deepNavy,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              if (_bookedForType == 'someone_else') {
                if (_guestNameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(backgroundColor: AppColors.error, content: Text('Please enter guest full name.')),
                  );
                  return;
                }
                if (!_guestEmailController.text.contains('@')) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(backgroundColor: AppColors.error, content: Text('Please enter a valid guest email.')),
                  );
                  return;
                }
                if (_guestPhoneController.text.trim().length < 10) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(backgroundColor: AppColors.error, content: Text('Please enter a 10-digit guest mobile number.')),
                  );
                  return;
                }
                if (_guestIdNumberController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(backgroundColor: AppColors.error, content: Text('Please enter guest ID proof number.')),
                  );
                  return;
                }
              }
              if (_purpose == 'other' && _purposeCustomController.text.trim().length < 3) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(backgroundColor: AppColors.error, content: Text('Please specify custom purpose (3 to 200 characters).')),
                );
                return;
              }
              setState(() => _bookingStep = 2);
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Next: Billing Settlement (Section 2)', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // STEP 2: BILL SETTLED BY
  Widget _buildStep2BillSettlement() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Section 2: Bill Settled By',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Lodging Charges Settled By *',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepNavy),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _lodgingBilledTo,
                decoration: const InputDecoration(labelText: 'Select Billing Party'),
                items: const [
                  DropdownMenuItem(value: 'visitor', child: Text('Visitor / Guest (Self)')),
                  DropdownMenuItem(value: 'indenter', child: Text('Indenter (Alumnus)')),
                  DropdownMenuItem(value: 'department', child: Text('Department Fund')),
                  DropdownMenuItem(value: 'institute', child: Text('Institute Main Fund')),
                  DropdownMenuItem(value: 'project_coordinator', child: Text('Project Coordinator (Sponsored Project)')),
                ],
                onChanged: (v) => setState(() => _lodgingBilledTo = v ?? 'visitor'),
              ),
              if (_lodgingBilledTo == 'project_coordinator') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _projectNumberController,
                  decoration: const InputDecoration(
                    labelText: 'Sponsored Project No. *',
                    hintText: 'e.g. R&D/DST/2026/01',
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Food & Dining Charges Settled By *',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepNavy),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _foodBilledTo,
                decoration: const InputDecoration(labelText: 'Select Food Settlement Party'),
                items: const [
                  DropdownMenuItem(value: 'visitor', child: Text('Visitor / Guest (Pay at dining hall)')),
                  DropdownMenuItem(value: 'indenter', child: Text('Indenter (Alumnus)')),
                  DropdownMenuItem(value: 'department', child: Text('Department Fund')),
                  DropdownMenuItem(value: 'institute', child: Text('Institute Main Fund')),
                ],
                onChanged: (v) => setState(() => _foodBilledTo = v ?? 'visitor'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Special Billing / Requisition Remarks',
                  hintText: 'e.g. Guest will pay by credit card at checkout desk',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.deepNavy,
                  side: const BorderSide(color: AppColors.deepNavy),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 1),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  if (_lodgingBilledTo == 'project_coordinator' && _projectNumberController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: AppColors.error, content: Text('Please enter Project No. for project billing.')),
                    );
                    return;
                  }
                  setState(() => _bookingStep = 3);
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Next: Indenter Details (Section 3)', style: TextStyle(fontWeight: FontWeight.w700)),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // STEP 3: INDENTER DETAILS
  Widget _buildStep3IndenterDetails() {
    final profile = ref.watch(alumniProfileProvider).asData?.value;
    String? userEmail;
    String? userName;
    try {
      final user = ref.watch(supabaseClientProvider).auth.currentUser;
      userEmail = user?.email;
      userName = user?.userMetadata?['full_name'] as String?;
    } catch (_) {}

    final name = profile?.fullName ?? userName ?? 'Alumnus';
    final designation = profile?.displayDesignation ?? 'Centenary Alumnus';
    final org = profile?.displayOrganisation ?? 'IIT (ISM) Dhanbad';
    final phone = profile?.contactNo ?? '—';
    final email = profile?.email ?? userEmail ?? '—';
    final admNo = profile?.admissionNo ?? 'Pending Verification';
    final batch = profile?.batchYear != null ? 'Class of ${profile!.batchYear}' : 'Centenary Alumnus';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Section 3: Indenter Details',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.heritageGold.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.badge_rounded, color: AppColors.deepNavy, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.deepNavy),
                        ),
                        Text(
                          '$designation · $org',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              _buildReviewRow('Admission No.', admNo),
              const SizedBox(height: 6),
              _buildReviewRow('Degree & Batch', batch),
              const SizedBox(height: 6),
              _buildReviewRow('Indenter Mobile', phone),
              const SizedBox(height: 6),
              _buildReviewRow('Indenter Email', email),
              const SizedBox(height: 14),
              Material(
                color: Colors.transparent,
                child: CheckboxListTile(
                  value: _indenterUndertakingAccepted,
                  onChanged: (v) => setState(() => _indenterUndertakingAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'I undertake responsibility as the Alumnus Indenter for this requisition and confirm all stated details are authentic.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.deepNavy,
                  side: const BorderSide(color: AppColors.deepNavy),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 2),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  if (!_indenterUndertakingAccepted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: AppColors.error, content: Text('Please accept the indenter undertaking.')),
                    );
                    return;
                  }
                  setState(() => _bookingStep = 4);
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Next: Rules & Guidelines (Section 4)', style: TextStyle(fontWeight: FontWeight.w700)),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // STEP 4: RULES / UNDERTAKINGS
  Widget _buildStep4RulesAndUndertakings() {
    final isSah = _facilityType == 'sah';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Section 4: Rules & Undertakings',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.deepNavy),
            ),
            TextButton(
              onPressed: () => _selectAllRules(!_allRulesAccepted),
              child: Text(
                _allRulesAccepted ? 'Deselect All' : 'Select All',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.heritageGold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Material(
            color: Colors.transparent,
            child: Column(
              children: [
                CheckboxListTile(
                  value: _ruleTimingAccepted,
                  onChanged: (v) => setState(() => _ruleTimingAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    isSah
                        ? '1. Timing Compliance: I agree to SAH check-in (12:00 PM) and check-out (10:00 AM) schedule.'
                        : '1. Timing Compliance: I agree to EDC 24-hour cycle check-in/out policy from the arrival timestamp.',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
                const Divider(height: 12),
                CheckboxListTile(
                  value: _ruleCancellationAccepted,
                  onChanged: (v) => setState(() => _ruleCancellationAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '2. Cancellation Policy: Requisitions require written cancellation at least 24 hours prior to arrival.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
                const Divider(height: 12),
                CheckboxListTile(
                  value: _rulePhotoIdAccepted,
                  onChanged: (v) => setState(() => _rulePhotoIdAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '3. Government ID Verification: Original Govt photo ID must be presented upon arrival at reception.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
                const Divider(height: 12),
                CheckboxListTile(
                  value: _ruleProhibitionAccepted,
                  onChanged: (v) => setState(() => _ruleProhibitionAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '4. Strict Prohibitions: Smoking, consumption of alcohol, narcotics, and gambling are strictly prohibited on campus premises.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
                const Divider(height: 12),
                CheckboxListTile(
                  value: _ruleFinancialAccepted,
                  onChanged: (v) => setState(() => _ruleFinancialAccepted = v ?? false),
                  activeColor: AppColors.deepNavy,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '5. Financial Liability: As indenter, I accept personal responsibility for all unpaid bills and property damages.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.deepNavy),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.deepNavy,
                  side: const BorderSide(color: AppColors.deepNavy),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 3),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  if (!_allRulesAccepted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: AppColors.error,
                        content: Text('Please accept all 5 institutional rules to proceed.'),
                      ),
                    );
                    return;
                  }
                  _recalculateTariff();
                  setState(() => _bookingStep = 5);
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Next: Review & Confirm (Section 5)', style: TextStyle(fontWeight: FontWeight.w700)),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // STEP 5: REVIEW & SUBMIT
  Widget _buildStep5ReviewAndSubmit() {
    final facilityLabel = _facilityType == 'sah' ? 'Senior Academic Hostel (SAH)' : 'Executive Development Centre (EDC)';
    final bookedForLabel = _bookedForType == 'someone_else'
        ? 'Guest (${_guestNameController.text.trim()} · $_guestRelationship)'
        : 'Self (Alumnus)';
    final purposeLabel = _getCanonicalPurposeLabel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Section 5: Review & Confirmation',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.deepNavy),
        ),
        const SizedBox(height: 10),

        // Summary Card mirroring the official form
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildReviewRow('Campus Facility', facilityLabel),
              const Divider(height: 14),
              _buildReviewRow('Beneficiary', bookedForLabel),
              const Divider(height: 14),
              _buildReviewRow('Room Preference', _roomType == 'suite' ? 'Executive Suite' : 'Standard Room'),
              const Divider(height: 14),
              _buildReviewRow(
                'Duration',
                '${_arrival.day}/${_arrival.month} to ${_departure.day}/${_departure.month} (${_departure.difference(_arrival).inDays} Nights)',
              ),
              const Divider(height: 14),
              _buildReviewRow('Rooms & Guests', '$_rooms Room(s) · $_persons Lodging'),
              const Divider(height: 14),
              _buildReviewRow('Purpose of Visit', purposeLabel),
              const Divider(height: 14),
              _buildReviewRow('Lodging Settled By', _lodgingBilledTo.toUpperCase()),
              const Divider(height: 14),
              _buildReviewRow('Tariff Schedule', 'Category C Alumni (₹${_roomType == "suite" ? "1,500" : "1,000"}/day)'),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Tariff Quote Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF9F3),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.heritageGold.withAlpha(160), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long, color: AppColors.deepNavy, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        _facilityType == 'sah' ? 'Official SAH Tariff Estimate' : 'Official EDC Tariff Estimate',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.deepNavy),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.heritageGold.withAlpha(40),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'GST 12%',
                      style: TextStyle(color: AppColors.deepNavy, fontWeight: FontWeight.w700, fontSize: 10.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_calculating)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator(color: AppColors.heritageGold, strokeWidth: 2),
                  ),
                )
              else if (_estimate != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${_estimate!.days} Night(s) × ${_estimate!.rooms} Room(s) @ ${fmtCurrency(_estimate!.unitRate)}',
                        style: const TextStyle(color: AppColors.charcoal, fontSize: 12.5),
                      ),
                    ),
                    Text(fmtCurrency(_estimate!.subtotal), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Goods & Services Tax (GST 12%)', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    Text(fmtCurrency(_estimate!.gst), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.muted)),
                  ],
                ),
                const Divider(height: 20, thickness: 1, color: Color(0xFFE2DCce)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Estimated Amount:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.deepNavy)),
                        Text('Payable upon check-in / checkout at reception desk', style: TextStyle(fontSize: 10, color: AppColors.muted)),
                      ],
                    ),
                    Text(
                      fmtCurrency(_estimate!.total),
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: AppColors.deepNavy),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.deepNavy,
                  side: const BorderSide(color: AppColors.deepNavy),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 4),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.heritageGold,
                  foregroundColor: AppColors.deepNavy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _submitting ? null : _submitBooking,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: AppColors.deepNavy, strokeWidth: 2),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send_rounded, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Submit Official Requisition',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.deepNavy)),
      ],
    );
  }

  Widget _buildMyBookingsTab() {
    final bookingsAsync = ref.watch(myBookingsProvider);

    return RefreshIndicator(
      color: AppColors.heritageGold,
      onRefresh: () async => ref.refresh(myBookingsProvider),
      child: bookingsAsync.when(
        data: (bookings) {
          if (bookings.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF3ECE0),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.hotel_outlined, size: 40, color: AppColors.heritageGold),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Bookings Found',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.deepNavy),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'You have no room requisitions logged. Use "New Requisition" to book campus accommodations.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: bookings.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final b = bookings[i];
              return _PrestigeBookingCard(
                booking: b,
                onCancel: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      title: const Text('Cancel Requisition?'),
                      content: Text('Are you sure you want to cancel requisition ${b.reference}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Yes, Cancel'),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await ref.read(bookingRepoProvider).cancelBooking(b.id, b.reference);
                    ref.invalidate(myBookingsProvider);
                    ref.invalidate(myActivitiesProvider);
                  }
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.heritageGold)),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 36),
              const SizedBox(height: 10),
              Text('Failed to load bookings: $err', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => ref.refresh(myBookingsProvider), child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepIndicatorPill extends StatelessWidget {
  const _StepIndicatorPill({
    required this.step,
    required this.title,
    required this.isActive,
    required this.isCompleted,
  });

  final String step;
  final String title;
  final bool isActive;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.transparent;
    Color fg = AppColors.muted;
    Color border = AppColors.line;

    if (isActive) {
      bg = AppColors.deepNavy;
      fg = Colors.white;
      border = AppColors.deepNavy;
    } else if (isCompleted) {
      bg = AppColors.heritageGold;
      fg = AppColors.deepNavy;
      border = AppColors.heritageGold;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          child: Center(
            child: isCompleted
                ? const Icon(Icons.check, size: 14, color: AppColors.deepNavy)
                : Text(
                    step,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
            color: isActive ? AppColors.deepNavy : AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _FacilitySelectionCard extends StatelessWidget {
  const _FacilitySelectionCard({
    required this.title,
    required this.code,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String code;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isGold = code == 'SAH';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? (isGold ? const Color(0xFFFAF7EE) : const Color(0xFFF3F6FA))
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? (isGold ? AppColors.heritageGold : AppColors.deepNavy) : AppColors.line,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: isGold ? const Color(0x18C9A24B) : const Color(0x180B1F3A),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  color: isSelected ? (isGold ? AppColors.heritageGold : AppColors.deepNavy) : AppColors.muted,
                  size: 24,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isGold ? AppColors.heritageGold.withAlpha(40) : AppColors.deepNavy.withAlpha(25),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isGold ? AppColors.heritageGold : AppColors.deepNavy,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    code,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                      color: isGold ? const Color(0xFF8E6A1B) : AppColors.deepNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.deepNavy),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10, color: AppColors.muted, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomSelectionCard extends StatelessWidget {
  const _RoomSelectionCard({
    required this.title,
    required this.subtitle,
    required this.priceText,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String priceText;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFAF7EE) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.heritageGold : AppColors.line,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  color: isSelected ? AppColors.heritageGold : AppColors.deepNavy,
                  size: 24,
                ),
                if (isSelected) const Icon(Icons.check_circle, color: AppColors.heritageGold, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.deepNavy),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted, height: 1.2),
            ),
            const SizedBox(height: 8),
            Text(
              priceText,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: isSelected ? const Color(0xFF916A1E) : AppColors.deepNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateSelectorTile extends StatelessWidget {
  const _DateSelectorTile({
    required this.label,
    required this.date,
    required this.time,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF9F9FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 3),
            Text(
              '${date.day}/${date.month}/${date.year}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.deepNavy),
            ),
            const SizedBox(height: 2),
            Text(
              time,
              style: const TextStyle(fontSize: 10.5, color: AppColors.heritageGold, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModalTimelineItem extends StatelessWidget {
  const _ModalTimelineItem({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.isActive,
    required this.isDone,
  });

  final String step;
  final String title;
  final String subtitle;
  final bool isActive;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone
                ? AppColors.success
                : isActive
                    ? AppColors.deepNavy
                    : AppColors.line,
          ),
          child: Center(
            child: isDone
                ? const Icon(Icons.check, color: Colors.white, size: 14)
                : Text(
                    step,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isActive ? Colors.white : AppColors.muted,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isActive ? AppColors.deepNavy : AppColors.muted,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrestigeBookingCard extends StatefulWidget {
  const _PrestigeBookingCard({required this.booking, required this.onCancel});

  final BookingRequest booking;
  final VoidCallback onCancel;

  @override
  State<_PrestigeBookingCard> createState() => _PrestigeBookingCardState();
}

class _PrestigeBookingCardState extends State<_PrestigeBookingCard> {
  bool _downloadingPdf = false;

  Future<void> _handleDownloadPdf() async {
    setState(() => _downloadingPdf = true);
    try {
      await ReceiptPdfService.downloadAndShare(widget.booking);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Failed to generate PDF: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final isPending = b.isPending;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060B1F3A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: b.isSah ? AppColors.heritageGold.withAlpha(30) : AppColors.deepNavy.withAlpha(20),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      b.isSah ? 'SAH' : 'EDC',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        color: b.isSah ? const Color(0xFF8E6A1B) : AppColors.deepNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    b.reference,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.deepNavy),
                  ),
                ],
              ),
              _buildStatusPill(b.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            b.isBookedForSomeoneElse
                ? 'Guest: ${b.guestName ?? b.visitorName} (${b.guestRelationship ?? "Guest"})'
                : 'Self (Alumnus): ${b.visitorName}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.deepNavy),
          ),
          const SizedBox(height: 4),
          Text(
            '${b.numRooms} Room(s) · ${b.roomType.toUpperCase()} · ${b.personsLodging} Guest(s)',
            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          Text(
            'Check-in: ${b.arrivalAt.day}/${b.arrivalAt.month}/${b.arrivalAt.year}  →  Check-out: ${b.departureAt.day}/${b.departureAt.month}/${b.departureAt.year}',
            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          if (b.roomNumber != null && b.roomNumber!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Text(
                'Allotted Room No.: ${b.roomNumber}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
          ],
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isPending)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error, width: 0.8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: widget.onCancel,
                  child: const Text('Cancel Requisition', style: TextStyle(fontSize: 11)),
                ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: Size.zero,
                ),
                icon: _downloadingPdf
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
                      )
                    : const Icon(Icons.picture_as_pdf, size: 14),
                label: const Text('Download PDF', style: TextStyle(fontSize: 11)),
                onPressed: _downloadingPdf ? null : _handleDownloadPdf,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(String status) {
    Color bg = const Color(0xFFFEF3C7);
    Color fg = const Color(0xFF92400E);
    String label = 'PENDING';

    final s = status.toLowerCase();
    if (s == 'confirmed' || s == 'approved') {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF166534);
      label = 'CONFIRMED';
    } else if (s.contains('rejected')) {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFF991B1B);
      label = 'REJECTED';
    } else if (s.contains('cancel')) {
      bg = const Color(0xFFF3F4F6);
      fg = const Color(0xFF4B5563);
      label = 'CANCELLED';
    } else if (s.contains('dean')) {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFF92400E);
      label = s.contains('approved') ? 'DEAN APPROVED' : 'WITH DEAN';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}
