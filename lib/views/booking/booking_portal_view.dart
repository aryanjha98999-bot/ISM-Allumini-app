import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../core/providers.dart';
import '../../data/models/booking.dart';
import '../../data/models/alumni_profile.dart';
import '../../core/utils/formatters.dart';

class BookingPortalView extends ConsumerStatefulWidget {
  const BookingPortalView({super.key});

  @override
  ConsumerState<BookingPortalView> createState() => _BookingPortalViewState();
}

class _BookingPortalViewState extends ConsumerState<BookingPortalView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Stepper state: 1 = Room & Dates, 2 = Guests & Purpose, 3 = Review & Submit
  int _bookingStep = 1;

  // Form state
  DateTime _arrival = DateTime.now().add(const Duration(days: 2));
  DateTime _departure = DateTime.now().add(const Duration(days: 4));
  int _rooms = 1;
  int _persons = 1;
  String _roomType = 'standard'; // 'standard' or 'suite'
  String _purpose = 'reunion';
  final _notesController = TextEditingController();
  TariffEstimate? _estimate;
  bool _calculating = false;
  bool _submitting = false;

  bool get _hasUnsavedInput =>
      _notesController.text.trim().isNotEmpty ||
      _rooms != 1 ||
      _persons != 1 ||
      _roomType != 'standard' ||
      _purpose != 'reunion';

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
    super.dispose();
  }

  Future<void> _handleBack() async {
    // If on "My Bookings" tab, switch to Booking tab
    if (_tabController.index == 1) {
      setState(() => _tabController.index = 0);
      return;
    }

    // Step 3 -> Step 2
    if (_bookingStep == 3) {
      setState(() => _bookingStep = 2);
      return;
    }

    // Step 2 -> Step 1
    if (_bookingStep == 2) {
      setState(() => _bookingStep = 1);
      return;
    }

    // Step 1: Check unsaved changes
    if (_hasUnsavedInput) {
      final shouldDiscard = await _showDiscardDialog();
      if (!shouldDiscard) return;
    }

    // Return to Home tab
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
          'Discard Changes?',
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
      final rate = _roomType == 'suite' ? 2500 : 1500;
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
          );
        });
      }
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _submitBooking() async {
    final diff = _arrival.difference(DateTime.now());
    if (diff.inHours < 24) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
            'Requisitions require at least 24 hours advance notice.',
          ),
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
      final b = await repo.createBooking(
        visitorName: visitorName,
        mobile: visitorMobile,
        email: visitorEmail,
        address: visitorAddress,
        purpose: _purpose,
        personsLodging: _persons,
        numRooms: _rooms,
        roomType: _roomType,
        arrivalAt: _arrival,
        departureAt: _departure,
      );

      ref.invalidate(myBookingsProvider);
      ref.invalidate(myActivitiesProvider);

      if (mounted) {
        setState(() {
          _bookingStep = 1;
          _notesController.clear();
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
                Icons.check_circle_rounded,
                color: AppColors.success,
                size: 36,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Booking Requisition Submitted',
              style: TextStyle(
                fontFamily: 'serif',
                fontWeight: FontWeight.w800,
                fontSize: 18,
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
                children: const [
                  _ModalTimelineItem(
                    step: '1',
                    title: 'Requested',
                    subtitle: 'Requisition logged under Category D (Alumnus)',
                    isActive: true,
                    isDone: true,
                  ),
                  SizedBox(height: 10),
                  _ModalTimelineItem(
                    step: '2',
                    title: 'Desk Review & Allotment',
                    subtitle: 'EDC Office verifies dates & assigns room number',
                    isActive: true,
                    isDone: false,
                  ),
                  SizedBox(height: 10),
                  _ModalTimelineItem(
                    step: '3',
                    title: 'Booking Done & Allotted',
                    subtitle: 'Digital arrival pass ready in "My Bookings"',
                    isActive: false,
                    isDone: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _tabController.index = 1);
                },
                child: const Text('View in My Bookings'),
              ),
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
          title: const Text('Guest House (EDC)'),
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
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
            tabs: const [
              Tab(
                icon: Icon(Icons.meeting_room, size: 20),
                text: 'New Requisition',
              ),
              Tab(icon: Icon(Icons.history, size: 20), text: 'My Bookings'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            // TAB 1: Stepper Requisition Form
            _buildStepperBody(),

            // TAB 2: My Bookings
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
        // Alumni Privilege Badge Card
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
            boxShadow: const [
              BoxShadow(
                color: Color(0x150B1F3A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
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
                      'Category D Privileged Tariff',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Concessional alumni rates applied automatically. Priority desk review.',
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

        // Stepper Progress Header
        _buildStepIndicator(),
        const SizedBox(height: 14),

        // Step-specific views
        if (_bookingStep == 1) _buildStep1RoomAndDates(),
        if (_bookingStep == 2) _buildStep2GuestsAndPurpose(),
        if (_bookingStep == 3) _buildStep3ReviewAndSubmit(),
      ],
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          _StepIndicatorPill(
            step: '1',
            title: 'Dates',
            isActive: _bookingStep == 1,
            isCompleted: _bookingStep > 1,
          ),
          Expanded(
            child: Container(
              height: 2,
              color: _bookingStep > 1 ? AppColors.heritageGold : AppColors.line,
            ),
          ),
          _StepIndicatorPill(
            step: '2',
            title: 'Guests',
            isActive: _bookingStep == 2,
            isCompleted: _bookingStep > 2,
          ),
          Expanded(
            child: Container(
              height: 2,
              color: _bookingStep > 2 ? AppColors.heritageGold : AppColors.line,
            ),
          ),
          _StepIndicatorPill(
            step: '3',
            title: 'Review',
            isActive: _bookingStep == 3,
            isCompleted: false,
          ),
        ],
      ),
    );
  }

  // STEP 1: Room Preference & Dates
  Widget _buildStep1RoomAndDates() {
    final isStayOver3Days = _departure.difference(_arrival).inDays > 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Step 1: Select Room Preference',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _RoomSelectionCard(
                title: 'Standard Deluxe',
                subtitle: 'Spacious AC room, Work Desk, En-suite bath',
                priceText: '₹1,500 / night',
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
                title: 'Executive Suite',
                subtitle: 'King bed, Living lounge, Centenary view',
                priceText: '₹2,500 / night',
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
        const SizedBox(height: 16),

        // DATES CARD
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060B1F3A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.calendar_month,
                    color: AppColors.heritageGold,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Dates & Duration',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateSelectorTile(
                      label: 'Check-In',
                      date: _arrival,
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _arrival,
                          firstDate: DateTime.now().add(
                            const Duration(hours: 24),
                          ),
                          lastDate: DateTime.now().add(
                            const Duration(days: 180),
                          ),
                        );
                        if (d != null) {
                          setState(() {
                            _arrival = d;
                            if (_departure.isBefore(_arrival)) {
                              _departure = _arrival.add(
                                const Duration(days: 1),
                              );
                            }
                          });
                          _recalculateTariff();
                        }
                      },
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F4EA),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.heritageGold.withAlpha(120),
                      ),
                    ),
                    child: Text(
                      '${_departure.difference(_arrival).inDays} Nights',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 10.5,
                        color: AppColors.deepNavy,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _DateSelectorTile(
                      label: 'Check-Out',
                      date: _departure,
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _departure,
                          firstDate: _arrival.add(const Duration(days: 1)),
                          lastDate: DateTime.now().add(
                            const Duration(days: 180),
                          ),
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
              if (isStayOver3Days) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.tint(AppColors.warning, 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.tint(AppColors.warning, 0.4),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Personal stays exceeding 3 days require administrative approval by the Dean/Super Admin.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.warning,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deepNavy,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              setState(() => _bookingStep = 2);
            },
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Continue to Guests & Purpose',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // STEP 2: Guests & Purpose
  Widget _buildStep2GuestsAndPurpose() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Step 2: Guests & Purpose',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060B1F3A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _rooms,
                      decoration: const InputDecoration(
                        labelText: 'No. of Rooms',
                      ),
                      items: [1, 2, 3, 4]
                          .map(
                            (n) => DropdownMenuItem(
                              value: n,
                              child: Text('$n Room(s)'),
                            ),
                          )
                          .toList(),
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
                      decoration: const InputDecoration(
                        labelText: 'Adult Guests',
                      ),
                      items: [1, 2, 3, 4, 5, 6]
                          .map(
                            (n) => DropdownMenuItem(
                              value: n,
                              child: Text('$n Person(s)'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _persons = v ?? 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _purpose,
                decoration: const InputDecoration(
                  labelText: 'Purpose of Campus Visit',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'reunion',
                    child: Text('Centenary Reunion / Batch Meet'),
                  ),
                  DropdownMenuItem(
                    value: 'convocation',
                    child: Text('Convocation / Guest Lecture'),
                  ),
                  DropdownMenuItem(
                    value: 'official',
                    child: Text('Official Institute Visit'),
                  ),
                  DropdownMenuItem(
                    value: 'personal',
                    child: Text('Personal Visit to Dhanbad'),
                  ),
                ],
                onChanged: (v) => setState(() => _purpose = v ?? 'reunion'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Special Notes / Requisition Instructions',
                  hintText:
                      'e.g. Arriving on train 12382, late check-in requested',
                ),
              ),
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
                  side: const BorderSide(color: AppColors.deepNavy, width: 1.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 1),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_back, size: 16),
                    SizedBox(width: 6),
                    Text('Back'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  _recalculateTariff();
                  setState(() => _bookingStep = 3);
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Review & Tariff Quote',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(width: 6),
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

  // STEP 3: Review & Submit
  Widget _buildStep3ReviewAndSubmit() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Step 3: Review & Submit Requisition',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            color: AppColors.deepNavy,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 10),

        // SUMMARY CARD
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
              _buildReviewRow(
                'Room Preference',
                _roomType == 'suite' ? 'Executive Suite' : 'Standard Deluxe',
              ),
              const Divider(height: 14),
              _buildReviewRow(
                'Duration',
                '${_arrival.day}/${_arrival.month} to ${_departure.day}/${_departure.month} (${_departure.difference(_arrival).inDays} Nights)',
              ),
              const Divider(height: 14),
              _buildReviewRow(
                'Rooms & Guests',
                '$_rooms Room(s) • $_persons Guest(s)',
              ),
              const Divider(height: 14),
              _buildReviewRow('Purpose', _purpose.toUpperCase()),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // TARIFF ESTIMATE CARD
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF9F3),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.heritageGold.withAlpha(160),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10C9A24B),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.receipt_long,
                        color: AppColors.deepNavy,
                        size: 18,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Official EDC Tariff Quote',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppColors.deepNavy,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.heritageGold.withAlpha(40),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'GST 12%',
                      style: TextStyle(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_calculating)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator(
                      color: AppColors.heritageGold,
                      strokeWidth: 2,
                    ),
                  ),
                )
              else if (_estimate != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${_estimate!.days} Night(s) × ${_estimate!.rooms} Room(s) @ ${fmtCurrency(_estimate!.unitRate)}',
                        style: const TextStyle(
                          color: AppColors.charcoal,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      fmtCurrency(_estimate!.subtotal),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Goods & Service Tax (GST 12%)',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      fmtCurrency(_estimate!.gst),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
                const Divider(
                  height: 20,
                  thickness: 1,
                  color: Color(0xFFE2DCce),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Estimated Payable:',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppColors.deepNavy,
                            ),
                          ),
                          Text(
                            'Payable upon check-in at EDC Reception',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      fmtCurrency(_estimate!.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: AppColors.deepNavy,
                      ),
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
                  side: const BorderSide(color: AppColors.deepNavy, width: 1.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => setState(() => _bookingStep = 2),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_back, size: 16),
                    SizedBox(width: 6),
                    Text('Back'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.heritageGold,
                  foregroundColor: AppColors.deepNavy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _submitting ? null : _submitBooking,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.deepNavy,
                          strokeWidth: 2,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send_rounded, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Submit Requisition',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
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
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.deepNavy,
          ),
        ),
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
                      child: const Icon(
                        Icons.hotel_outlined,
                        size: 40,
                        color: AppColors.heritageGold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Bookings Found',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'You have no room requisitions logged. Use "New Requisition" to book guest house rooms.',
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
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      title: const Text('Cancel Requisition?'),
                      content: Text(
                        'Are you sure you want to cancel requisition ${b.reference}?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('No'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Yes, Cancel'),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await ref
                        .read(bookingRepoProvider)
                        .cancelBooking(b.id, b.reference);
                    ref.invalidate(myBookingsProvider);
                    ref.invalidate(myActivitiesProvider);
                  }
                },
              );
            },
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.heritageGold),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 36),
              const SizedBox(height: 10),
              Text(
                'Failed to load bookings: $err',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.refresh(myBookingsProvider),
                child: const Text('Retry'),
              ),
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

    return Row(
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
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
            color: isActive ? AppColors.deepNavy : AppColors.muted,
          ),
        ),
      ],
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
                  color: isSelected
                      ? AppColors.heritageGold
                      : AppColors.deepNavy,
                  size: 24,
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.heritageGold,
                    size: 18,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.deepNavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.muted,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              priceText,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: isSelected
                    ? const Color(0xFF916A1E)
                    : AppColors.deepNavy,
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
    required this.onTap,
  });

  final String label;
  final DateTime date;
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
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${date.day}/${date.month}/${date.year}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.deepNavy,
              ),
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

class _PrestigeBookingCard extends StatelessWidget {
  const _PrestigeBookingCard({required this.booking, required this.onCancel});

  final BookingRequest booking;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isPending = booking.status == 'pending';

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
              Text(
                booking.reference,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: AppColors.deepNavy,
                ),
              ),
              StatusChip(booking.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${booking.numRooms} × ${booking.roomType.toUpperCase()} Room(s)',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'Stay: ${booking.arrivalAt.day}/${booking.arrivalAt.month} to ${booking.departureAt.day}/${booking.departureAt.month}',
            style: const TextStyle(fontSize: 12, color: AppColors.charcoal),
          ),
          if (booking.roomNumber != null) ...[
            const SizedBox(height: 4),
            Text(
              'Allotted Room: ${booking.roomNumber}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.success,
                fontSize: 12,
              ),
            ),
          ],
          if (isPending) ...[
            const Divider(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text('Cancel Request'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
