import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../providers.dart';
import '../../data/models/alumni_profile.dart';

class VerificationGuard {
  static bool check(BuildContext context, WidgetRef ref) {
    final profile = ref.read(alumniProfileProvider).asData?.value;
    if (profile?.verificationStatus == 'verified') {
      return true;
    }
    showGatingDialog(context, profile);
    return false;
  }

  static void showGatingDialog(BuildContext context, AlumniProfile? profile) {
    final isRejected = profile?.verificationStatus == 'rejected';

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.ivory,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isRejected
                      ? AppColors.error.withAlpha(120)
                      : AppColors.heritageGold.withAlpha(140),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x330B1F3A),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.tint(
                        isRejected ? AppColors.error : AppColors.heritageGold,
                        0.15,
                      ),
                    ),
                    child: Icon(
                      isRejected
                          ? Icons.highlight_off_rounded
                          : Icons.pending_actions_rounded,
                      color: isRejected
                          ? AppColors.error
                          : AppColors.heritageGold,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isRejected ? 'Verification not approved' : 'Verification pending',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.deepNavy,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRejected
                        ? 'Your verification was not approved. Please contact support or update your details in your profile.'
                        : 'You are not verified yet. You can use this feature once the institute verifies your alumni record.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.ink,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.deepNavy),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            context.push('/profile');
                          },
                          child: const Text(
                            'View profile',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.deepNavy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.deepNavy,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text(
                            'Dismiss',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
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
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: curved, child: child),
        );
      },
    );
  }
}

class VerificationPendingBanner extends StatelessWidget {
  const VerificationPendingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.tint(AppColors.heritageGold, 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.heritageGold.withAlpha(150)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.access_time_filled_rounded,
            color: AppColors.deepNavy,
            size: 20,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Verification Pending: Your profile is being reviewed by the Alumni Cell.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.deepNavy,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => context.push('/profile'),
            child: const Text(
              'View',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.deepNavy,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
