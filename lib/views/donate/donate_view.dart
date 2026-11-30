import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/verification_guard.dart';
import '../../core/providers.dart';
import '../../core/utils/formatters.dart';

class DonateView extends ConsumerStatefulWidget {
  const DonateView({super.key});

  @override
  ConsumerState<DonateView> createState() => _DonateViewState();
}

class _DonateViewState extends ConsumerState<DonateView> {
  String _selectedCategory = 'Campus Infrastructure Development';
  final _customCauseController = TextEditingController();
  num _selectedAmount = 10000;
  final _customAmountController = TextEditingController(text: '10,000');
  bool _loading = false;

  final List<String> _causeCategories = [
    'Campus Infrastructure Development',
    'Student Scholarships & Financial Aid',
    'Research & Innovation Fund',
    'Centenary Celebration Fund',
    'Sports & Cultural Facilities',
    'Chair Professorship & Faculty Support',
    'Other (specify your own cause)',
  ];

  final List<Map<String, dynamic>> _presetAmounts = [
    {'amount': 10000, 'badge': '₹10K', 'display': '₹10,000'},
    {'amount': 15000, 'badge': '₹15K', 'display': '₹15,000'},
    {'amount': 100000, 'badge': '₹1L', 'display': '₹1,00,000'},
    {'amount': 500000, 'badge': '₹5L', 'display': '₹5,00,000'},
    {'amount': 5000000, 'badge': '₹50L', 'display': '₹50,00,000'},
    {'amount': 10000000, 'badge': '₹1Cr', 'display': '₹1,00,00,000'},
  ];

  @override
  void dispose() {
    _customAmountController.dispose();
    _customCauseController.dispose();
    super.dispose();
  }

  int get _parsedAmount {
    final clean =
        _customAmountController.text.replaceAll(',', '').replaceAll(' ', '');
    return int.tryParse(clean) ?? 0;
  }

  String get _amountInWords {
    final val = _parsedAmount;
    if (val <= 0) return '';
    return numberToIndianWords(val);
  }

  void _onAmountChanged(String val) {
    final digits = val.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      setState(() => _selectedAmount = 0);
      return;
    }
    final intVal = int.tryParse(digits) ?? 0;
    final formatted = formatIndianNumber(intVal);
    if (_customAmountController.text != formatted) {
      _customAmountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() => _selectedAmount = intVal);
  }

  Future<void> _handleDonate() async {
    if (!VerificationGuard.check(context, ref)) {
      return;
    }
    final amount = _parsedAmount;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Please enter a valid contribution amount.'),
        ),
      );
      return;
    }

    if (_selectedCategory == 'Other (specify your own cause)') {
      final custom = _customCauseController.text.trim();
      if (custom.length < 3 || custom.length > 100) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Please specify your custom cause (3 to 100 characters).',
            ),
          ),
        );
        return;
      }
    }

    // High value pledge confirmation (≥ ₹1 Lakh)
    if (amount >= 100000) {
      final confirmed = await _showPledgeConfirmationSheet(amount);
      if (!confirmed) return;
    }

    _proceedToPayment(amount);
  }

  /// Wrapped payment gateway code path for straightforward re-enabling in the future.
  void _proceedToPayment(int amount) {
    // Requirements: Show toast/snackbar saying "Payment functionality will be added soon",
    // do NOT navigate anywhere, do NOT call any payment gateway or create any payment record.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.deepNavy,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 3),
        content: Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.heritageGold, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Payment functionality will be added soon',
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showPledgeConfirmationSheet(int amount) async {
    final causeDisplay =
        _selectedCategory == 'Other (specify your own cause)'
            ? _customCauseController.text.trim()
            : _selectedCategory;

    final res = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.heritageGold.withAlpha(40),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium,
                    color: AppColors.heritageGold,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Confirm Philanthropic Contribution',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFBF9F4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.heritageGold.withAlpha(140),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Endowment Cause',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  Text(
                    causeDisplay,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  const Divider(height: 16),
                  const Text(
                    'Contribution Amount',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                  Text(
                    '₹${formatIndianNumber(amount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  Text(
                    numberToIndianWords(amount),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.heritageGold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Contributions of ₹1,00,000 and above qualify for perpetual endowment naming opportunities and institutional donor honor roll recognition under Section 80G tax exemption.',
              style: TextStyle(fontSize: 11, color: AppColors.charcoal, height: 1.3),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Review'),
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
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Proceed to Gateway'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return res ?? false;
  }

  /// Preserved gateway implementation for when payment processing is re-enabled.
  // ignore: unused_element
  Future<void> _proceedToGateway(int amount) async {
    setState(() => _loading = true);

    try {
      final repo = ref.read(activityRepoProvider);
      final customCause = _selectedCategory == 'Other (specify your own cause)'
          ? _customCauseController.text.trim()
          : null;

      // 1. Log donation intent before redirecting
      await repo.logDonationIntent(
        category: _selectedCategory,
        customCause: customCause,
        amount: amount,
      );
      ref.invalidate(myActivitiesProvider);

      // 2. Fetch official URL and launch in external browser
      final baseUrl = await repo.fetchDonationUrl();
      final effectiveCause = customCause ?? _selectedCategory;
      final uri = Uri.parse(
        '$baseUrl?category=${Uri.encodeComponent(effectiveCause)}&amount=$amount',
      );

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(
          Uri.parse(baseUrl),
          mode: LaunchMode.externalApplication,
        );
      }

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(Icons.volunteer_activism, color: AppColors.heritageGold),
                SizedBox(width: 10),
                Text('Thank You, Alumnus!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your contribution intent has been registered with the IIT (ISM) Dhanbad Alumni Development Foundation.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F4EA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.heritageGold.withAlpha(120),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cause: $effectiveCause',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pledged: ₹${formatIndianNumber(amount)} (Section 80G Tax-Exempt)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.heritageGold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'You have been directed to the official payment portal to securely complete your transfer.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepNavy,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Understood'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not open gateway: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => ref.read(navigationProvider.notifier).switchTab(0),
        ),
        title: const Text(
          'Give Back to Alma Mater',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.deepNavy,
            letterSpacing: 0.1,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: CentenaryRibbon(compact: true),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.line),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        children: [
          // Philanthropy Impact Counter Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A2242), Color(0xFF143868)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.heritageGold.withAlpha(160)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x180B1F3A),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Century of Impact · 1926–2026',
                  style: TextStyle(
                    color: AppColors.softGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Empowering the Next Generation of Pioneers',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your tax-exempt contribution directly empowers cutting-edge research laboratories, merit scholarships, and centenary campus modernisation.',
                  style: TextStyle(
                    color: Color(0xFFDED8C7),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: Color(0x30C9A24B), height: 1),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: const [
                    _StatItem(value: '100 Yrs', label: 'Legacy'),
                    _StatDivider(),
                    _StatItem(value: '₹25+ Cr', label: 'Endowments'),
                    _StatDivider(),
                    _StatItem(value: '1,200+', label: 'Scholars'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Select Cause (Item 10)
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
                      Icons.volunteer_activism,
                      color: AppColors.heritageGold,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Cause of Fund',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppColors.deepNavy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Cause *',
                  ),
                  items: _causeCategories.map((c) {
                    return DropdownMenuItem(
                      value: c,
                      child: Text(
                        c,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedCategory = val);
                    }
                  },
                ),
                if (_selectedCategory ==
                    'Other (specify your own cause)') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _customCauseController,
                    maxLength: 100,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Specify your cause *',
                      hintText: 'e.g. Centenary Robotics & Drone Innovation Lab',
                      helperText:
                          '${_customCauseController.text.length}/100 characters (3-100 required)',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Contribution Amount (Item 11)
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
                      Icons.currency_rupee,
                      color: AppColors.heritageGold,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Contribution Amount',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppColors.deepNavy,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Select a preset or enter your custom pledge amount',
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                const SizedBox(height: 12),

                // Preset amount tiles
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: _presetAmounts.map((preset) {
                    final int amt = preset['amount'] as int;
                    final String badge = preset['badge'] as String;
                    final String display = preset['display'] as String;
                    final isSelected = _selectedAmount == amt;

                    return ChoiceChip(
                      label: Text('$display ($badge)'),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() {
                          _selectedAmount = amt;
                          _customAmountController.text =
                              formatIndianNumber(amt);
                        });
                      },
                      selectedColor: AppColors.deepNavy,
                      backgroundColor: const Color(0xFFF7F4EA),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.deepNavy
                              : AppColors.heritageGold.withAlpha(120),
                          width: isSelected ? 1.6 : 1.0,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),
                TextField(
                  controller: _customAmountController,
                  keyboardType: TextInputType.number,
                  onChanged: _onAmountChanged,
                  decoration: const InputDecoration(
                    labelText: 'Pledge Amount (INR) *',
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.deepNavy,
                    ),
                  ),
                ),

                if (_amountInWords.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF7EE),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.heritageGold.withAlpha(100),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.record_voice_over_outlined,
                          size: 15,
                          color: AppColors.heritageGold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '₹${formatIndianNumber(_parsedAmount)}: $_amountInWords',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.deepNavy,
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
          const SizedBox(height: 14),

          // Section 80G Tax Exemption Guarantee
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7F0),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.heritageGold.withAlpha(140)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.verified_user,
                  color: AppColors.heritageGold,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '100% Tax-Exemption Guarantee (Section 80G)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: AppColors.deepNavy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'All donations to IIT (ISM) Dhanbad are eligible for 100% deduction under Section 80G of the Indian Income Tax Act. Official 80G receipt issued automatically.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Action Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.deepNavy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 3,
                shadowColor: const Color(0x300B1F3A),
              ),
              onPressed: _loading ? null : _handleDonate,
              icon: _loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.lock_outline,
                      color: AppColors.softGold,
                      size: 18,
                    ),
              label: Text(
                _loading
                    ? 'Connecting to Institute Gateway...'
                    : 'Proceed to Official Gateway',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 16,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.softGold,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 24, color: Colors.white.withAlpha(40));
  }
}
