import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class IsmAlumniApp extends ConsumerStatefulWidget {
  const IsmAlumniApp({super.key});

  @override
  ConsumerState<IsmAlumniApp> createState() => _IsmAlumniAppState();
}

class _IsmAlumniAppState extends ConsumerState<IsmAlumniApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenAuthEvents();
    _checkExpiry();
  }

  void _listenAuthEvents() {
    try {
      final client = ref.read(supabaseClientProvider);
      client.auth.onAuthStateChange.listen((data) {
        final event = data.event;
        debugPrint('[AUTH_EVENT] onAuthStateChange: $event, session: ${data.session != null}');
        if (event == AuthChangeEvent.passwordRecovery) {
          debugPrint('[AUTH_EVENT] Password recovery detected -> navigating to /reset-password');
          final router = ref.read(routerProvider);
          router.go('/reset-password');
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkExpiry();
    }
  }

  Future<void> _checkExpiry() async {
    try {
      final repo = ref.read(authRepoProvider);
      final expired = await repo.checkAndEnforceSessionExpiry();
      if (expired && mounted) {
        final router = ref.read(routerProvider);
        router.go('/login');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Session expired, please log in again'),
          ),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'IIT (ISM) Dhanbad - Alumni',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
    );
  }
}
