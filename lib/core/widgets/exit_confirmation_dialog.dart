import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Premium dialog confirming whether the user wants to leave the application.
class ExitConfirmationDialog extends StatelessWidget {
  const ExitConfirmationDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        tween: Tween(begin: 0.85, end: 1.0),
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.ivory,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.heritageGold.withAlpha(120),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x350B1F3A),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Heritage Emblem / Crest
              Container(
                width: 64,
                height: 64,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.royalNavy,
                  border: Border.all(color: AppColors.heritageGold, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x25C9A24B),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Image.asset(
                  'assets/branding/logo_circle.png',
                  fit: BoxFit.contain,
                  errorBuilder: (ctx, err, stack) => const Icon(
                    Icons.school_rounded,
                    color: AppColors.heritageGold,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Centenary subtitle badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x18C9A24B),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.heritageGold.withAlpha(80),
                  ),
                ),
                child: const Text(
                  '100 YEARS • 1926–2026',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF8A641A),
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Title
              const Text(
                'Leave IIT (ISM) Alumni App?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.deepNavy,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),

              // Body
              const Text(
                'Are you sure you want to exit?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF4A4A4F),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 24),

              // Action Buttons: Stay (Primary Gold) & Exit (Secondary Navy Outline)
              Row(
                children: [
                  // Exit (Secondary)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.deepNavy,
                        side: const BorderSide(
                          color: AppColors.deepNavy,
                          width: 1.4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text(
                        'Exit',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Stay (Primary Gold)
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.heritageGold,
                        foregroundColor: AppColors.deepNavy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                      ),
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text(
                        'Stay',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
