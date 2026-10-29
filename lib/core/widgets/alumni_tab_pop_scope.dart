import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers.dart';
import '../router/back_handler.dart';
import 'exit_confirmation_dialog.dart';

/// Wraps any root tab view in PopScope to intercept system back presses:
/// - If tabIndex != 0 (Notices, Book Stay, Donate, Activity): switches back to Home tab (0).
/// - If tabIndex == 0 (Home): displays the prestige Exit Confirmation Dialog.
class AlumniTabPopScope extends ConsumerWidget {
  const AlumniTabPopScope({
    super.key,
    required this.child,
    required this.tabIndex,
  });

  final Widget child;
  final int tabIndex;

  static DateTime? _lastBackPressTime;

  static Future<void> handleTabBack({
    required BuildContext context,
    required WidgetRef ref,
    required int tabIndex,
  }) async {
    // 1. If any dialog, modal bottom sheet, or route can pop in the Navigator, pop it
    final nav = Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      nav.pop();
      return;
    }

    // 2. Non-Home tab -> switch directly to Home tab (Tab 0)
    if (tabIndex != 0) {
      ref.read(navigationProvider.notifier).switchTab(0);
      try {
        if (context.mounted) {
          context.go('/home');
        }
      } catch (_) {
        // Fallback if rendered outside GoRouter in isolated widget tests
      }
      return;
    }

    // 3. Home tab -> Double-back-to-exit snackbar (if enabled)
    if (BackHandler.useDoubleBackToExit) {
      final now = DateTime.now();
      if (_lastBackPressTime == null ||
          now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
        _lastBackPressTime = now;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
      await SystemNavigator.pop();
      return;
    }

    // 4. Home tab -> Show Exit Confirmation Dialog
    final shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const ExitConfirmationDialog(),
    );

    if (shouldExit == true) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await handleTabBack(context: context, ref: ref, tabIndex: tabIndex);
      },
      child: child,
    );
  }
}
