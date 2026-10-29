import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers.dart';
import '../widgets/exit_confirmation_dialog.dart';

/// Centralized back button and gesture navigation handler for the Alumni App.
class BackHandler {
  /// Set to true to use double-back-to-exit snackbar instead of exit dialog.
  /// Defaults to false as specified (showing the prestige Exit Confirmation Dialog).
  static const bool useDoubleBackToExit = false;

  static DateTime? _lastBackPressTime;

  /// Handles back navigation when triggered from the main shell.
  static Future<void> handleShellBack({
    required BuildContext context,
    required WidgetRef ref,
    required StatefulNavigationShell navigationShell,
  }) async {
    // 1. Check if the root/nested navigator can pop (e.g. modals, dialogs)
    final navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return;
    }

    final currentIndex = navigationShell.currentIndex;

    // 2. If user is on any non-Home tab (Notices, Book Stay, Donate, Activity)
    // -> Switch smoothly back to the Home tab (tab 0).
    // Do NOT exit app and do NOT pop to login screen.
    if (currentIndex != 0) {
      ref.read(navigationProvider.notifier).switchTab(0);
      return;
    }

    // 3. User is on the Home tab (index 0)
    // Option A: Double back to exit (if flag enabled)
    if (useDoubleBackToExit) {
      final now = DateTime.now();
      if (_lastBackPressTime == null ||
          now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
        _lastBackPressTime = now;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
      await SystemNavigator.pop();
      return;
    }

    // Option B: Premium Exit Confirmation Dialog
    final shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const ExitConfirmationDialog(),
    );

    if (shouldExit == true) {
      await SystemNavigator.pop();
    }
  }
}
