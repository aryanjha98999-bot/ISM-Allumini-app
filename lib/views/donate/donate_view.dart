import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../core/providers.dart';
import '../../core/utils/formatters.dart';

class DonateView extends ConsumerStatefulWidget {
  const DonateView({super.key});

  @override
  ConsumerState<DonateView> createState() => _DonateViewState();
}

class _DonateViewState extends ConsumerState<DonateView> {
  String _selectedCategory = 'Centenary Heritage & Legacy Fund';
  num _selectedAmount = 5000;
  final _customAmountController = TextEditingController();
  bool _isCustom = false;
  bool _loading = false;

  final List<Map<String, dynamic>> _causes = [
    {
      'title': 'Centenary Heritage & Legacy Fund',
      'desc': 'Preserving iconic campus heritage buildings and celebrating 100 years (1926–2026).',
      'icon': Icons.castle_outlined,
      'badge': 'Centenary Flagship',
    },
    {
      'title': 'Merit-cum-Means Student Scholarships',
      'desc': 'Providing financial freedom to brilliant underprivileged engineering scholars.',
      'icon': Icons.school_outlined,
      'badge': '1,200+ Beneficiaries',
    },
    {
      'title': 'Advanced Energy & Earth Tech Labs',
      'desc': 'Modernising mining, geophysical, and renewable energy research facilities.',
      'icon': Icons.science_outlined,
      'badge': 'World-Class Research',
    },
    {
      'title': 'Alumni Memorial Library & Archives',
      'desc': 'Digitising 100 years of rare geological manuscripts, maps, and mineral archives.',
      'icon': Icons.auto_stories_outlined,
      'badge': 'Digital Heritage',
    },
  ];

  final List<num> _quickAmounts = [2500, 5000, 10000, 25000, 50000, 100000];

  @override
  void dispose() {
    _customAmountController.dispose();
    super.dispose();
  }

  Future<void> _handleDonate() async {
    final amount = _isCustom
        ? (num.tryParse(_customAmountController.text) ?? 1000)
        : _selectedAmount;

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Please select or enter a valid contribution amount.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final repo = ref.read(activityRepoProvider);

      // 1. Log donation intent before redirecting
      await repo.logDonationIntent(category: _selectedCategory, amount: amount);
      ref.invalidate(myActivitiesProvider);

      // 2. Fetch official URL and launch in external browser
      final baseUrl = await repo.fetchDonationUrl();
      final uri = Uri.parse(
        '$baseUrl?category=${Uri.encodeComponent(_selectedCategory)}&amount=$amount',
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
                        'Cause: $_selectedCategory',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pledged: ${fmtCurrency(amount)} (Section 80G Tax-Exempt)',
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

          // Select Cause
          const Text(
            'Select Cause or Fund',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: AppColors.deepNavy,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Choose where your contribution makes a direct impact',
            style: TextStyle(color: AppColors.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 10),

          ..._causes.map((c) {
            final title = c['title'] as String;
            final desc = c['desc'] as String;
            final icon = c['icon'] as IconData;
            final badge = c['badge'] as String;
            final isSelected = _selectedCategory == title;

            return Container(
              margin: const EdgeInsets.only(bottom: 9),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFF9F6ED) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? AppColors.heritageGold : AppColors.line,
                  width: isSelected ? 1.8 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? const Color(0x18C9A24B)
                        : const Color(0x060B1F3A),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _selectedCategory = title),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.deepNavy
                                : const Color(0xFFF7F4EA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            icon,
                            color: isSelected
                                ? AppColors.softGold
                                : AppColors.deepNavy,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: isSelected
                                            ? AppColors.deepNavy
                                            : AppColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.heritageGold.withAlpha(
                                        35,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      badge,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.deepNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                desc,
                                style: const TextStyle(
                                  fontSize: 11,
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
                ),
              ),
            );
          }),

          const SizedBox(height: 12),

          // Contribution Amount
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
                const Text(
                  'Select Contribution Amount (INR)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.deepNavy,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    ..._quickAmounts.map((amt) {
                      final isSelected = !_isCustom && _selectedAmount == amt;
                      return ChoiceChip(
                        label: Text(fmtCurrency(amt)),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() {
                            _isCustom = false;
                            _selectedAmount = amt;
                          });
                        },
                        selectedColor: AppColors.deepNavy,
                        backgroundColor: const Color(0xFFF7F4EA),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppColors.deepNavy,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.deepNavy
                                : AppColors.heritageGold.withAlpha(120),
                          ),
                        ),
                      );
                    }),
                    ChoiceChip(
                      label: const Text('Custom Amount'),
                      selected: _isCustom,
                      onSelected: (_) => setState(() => _isCustom = true),
                      selectedColor: AppColors.deepNavy,
                      backgroundColor: const Color(0xFFF7F4EA),
                      labelStyle: TextStyle(
                        color: _isCustom ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _isCustom
                              ? AppColors.deepNavy
                              : AppColors.heritageGold.withAlpha(120),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_isCustom) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _customAmountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Enter Custom Amount (₹)',
                      prefixText: '₹ ',
                      prefixStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.deepNavy,
                      ),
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
