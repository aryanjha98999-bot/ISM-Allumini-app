import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/back_handler.dart';
import '../../core/widgets/verification_guard.dart';

class AlumniShell extends ConsumerStatefulWidget {
  const AlumniShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AlumniShell> createState() => _AlumniShellState();
}

class _AlumniShellState extends ConsumerState<AlumniShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(navigationProvider.notifier).updateShell(widget.navigationShell);
    });
  }

  @override
  void didUpdateWidget(covariant AlumniShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.navigationShell.currentIndex !=
        widget.navigationShell.currentIndex) {
      ref.read(navigationProvider.notifier).updateShell(widget.navigationShell);
    }
  }

  void _onTap(int index) {
    if (index == 2 || index == 3) {
      if (!VerificationGuard.check(context, ref)) {
        return;
      }
    }
    final isCurrent = index == widget.navigationShell.currentIndex;
    widget.navigationShell.goBranch(index, initialLocation: isCurrent);
    ref.read(navigationProvider.notifier).updateShell(widget.navigationShell);
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = widget.navigationShell.currentIndex;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await BackHandler.handleShellBack(
          context: context,
          ref: ref,
          navigationShell: widget.navigationShell,
        );
      },
      child: Scaffold(
        body: widget.navigationShell,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF07172C),
            border: const Border(
              top: BorderSide(color: Color(0x35C9A24B), width: 1.2),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(80),
                blurRadius: 18,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: _PrestigeNavItem(
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      label: 'Home',
                      isSelected: currentIndex == 0,
                      onTap: () => _onTap(0),
                    ),
                  ),
                  Expanded(
                    child: _PrestigeNavItem(
                      icon: Icons.campaign_outlined,
                      activeIcon: Icons.campaign_rounded,
                      label: 'Notices',
                      isSelected: currentIndex == 1,
                      onTap: () => _onTap(1),
                    ),
                  ),
                  Expanded(
                    child: _PrestigeNavItem(
                      icon: Icons.hotel_outlined,
                      activeIcon: Icons.hotel_rounded,
                      label: 'Book Stay',
                      isSelected: currentIndex == 2,
                      onTap: () => _onTap(2),
                    ),
                  ),
                  Expanded(
                    child: _PrestigeNavItem(
                      icon: Icons.volunteer_activism_outlined,
                      activeIcon: Icons.volunteer_activism_rounded,
                      label: 'Donate',
                      isSelected: currentIndex == 3,
                      onTap: () => _onTap(3),
                    ),
                  ),
                  Expanded(
                    child: _PrestigeNavItem(
                      icon: Icons.auto_stories_outlined,
                      activeIcon: Icons.auto_stories_rounded,
                      label: 'Activity',
                      isSelected: currentIndex == 4,
                      onTap: () => _onTap(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrestigeNavItem extends StatelessWidget {
  const _PrestigeNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: const Color(0x25C9A24B),
        highlightColor: const Color(0x10C9A24B),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(
                  horizontal: isSelected ? 12 : 0,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0x2EC9A24B)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  isSelected ? activeIcon : icon,
                  size: 23,
                  color: isSelected
                      ? const Color(0xFFDFBA6B)
                      : const Color(0xFF8E9BAE),
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                  color: isSelected
                      ? const Color(0xFFDFBA6B)
                      : const Color(0xFF8E9BAE),
                  letterSpacing: isSelected ? 0.2 : 0.0,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
