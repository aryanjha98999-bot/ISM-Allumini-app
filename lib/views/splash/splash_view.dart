import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with TickerProviderStateMixin {
  late final AnimationController _mainAnimController;
  late final AnimationController _pulseController;

  // Staggered animations
  late final Animation<double> _bgZoomAnim;
  late final Animation<double> _buildingFadeAnim;
  late final Animation<double> _overlayFadeAnim;
  late final Animation<double> _crestScaleAnim;
  late final Animation<double> _crestFadeAnim;
  late final Animation<double> _textSlideAnim;
  late final Animation<double> _textFadeAnim;
  late final Animation<double> _progressAnim;

  @override
  void initState() {
    super.initState();

    _mainAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    // 1. Ken-Burns subtle zoom on the heritage artwork (0.0 to 1.0)
    _bgZoomAnim = Tween<double>(begin: 1.15, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.0, 0.9, curve: Curves.easeOutCubic),
      ),
    );

    // 2. Building art entrance fade
    _buildingFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeIn),
      ),
    );

    // 3. Dark dramatic vignette overlay fade
    _overlayFadeAnim = Tween<double>(begin: 0.2, end: 0.82).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.1, 0.6, curve: Curves.easeInOut),
      ),
    );

    // 4. Central Crest Scale & Fade (0.25 to 0.65)
    _crestScaleAnim = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.25, 0.65, curve: Curves.easeOutBack),
      ),
    );
    _crestFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.25, 0.55, curve: Curves.easeIn),
      ),
    );

    // 5. Typography Entrance (0.45 to 0.85)
    _textSlideAnim = Tween<double>(begin: 24.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.45, 0.85, curve: Curves.easeOutCubic),
      ),
    );
    _textFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.45, 0.75, curve: Curves.easeIn),
      ),
    );

    // 6. Progress bar filling (0.35 to 0.95)
    _progressAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainAnimController,
        curve: const Interval(0.35, 0.95, curve: Curves.easeInOutCubic),
      ),
    );

    _mainAnimController.forward();

    // Session resolution & navigate
    Future.delayed(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      try {
        final session = Supabase.instance.client.auth.currentSession;
        final user = Supabase.instance.client.auth.currentUser;
        if (session != null || user != null) {
          context.go('/home');
          return;
        }
      } catch (_) {}
      try {
        context.go('/login');
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _mainAnimController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF040E1B),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Ken-Burns Animated Heritage Building Background
          AnimatedBuilder(
            animation: _mainAnimController,
            builder: (context, child) {
              return Opacity(
                opacity: _buildingFadeAnim.value,
                child: Transform.scale(
                  scale: _bgZoomAnim.value,
                  alignment: Alignment.topCenter,
                  child: Image.asset(
                    'assets/branding/heritage_building.jpg',
                    fit: BoxFit.cover,
                    width: screenSize.width,
                    height: screenSize.height,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              );
            },
          ),

          // 2. Multi-tier Royal Gradient & Vignette Overlay
          AnimatedBuilder(
            animation: _mainAnimController,
            builder: (context, child) {
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF040E1B).withAlpha((140 * _overlayFadeAnim.value).toInt()),
                      const Color(0xFF07172C).withAlpha((210 * _overlayFadeAnim.value).toInt()),
                      const Color(0xFF040E1B).withAlpha((250 * _overlayFadeAnim.value).toInt()),
                      const Color(0xFF02070D),
                    ],
                    stops: const [0.0, 0.42, 0.75, 1.0],
                  ),
                ),
              );
            },
          ),

          // 3. Subtle Animated Golden Ambient Glow behind Logo
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final pulse = _pulseController.value;
              return Positioned(
                top: screenSize.height * 0.22,
                left: (screenSize.width - 240) / 2,
                child: Opacity(
                  opacity: 0.35 + (0.25 * pulse),
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFDFBA6B).withAlpha(120),
                          const Color(0xFFC9A24B).withAlpha(40),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // 4. Foreground Content (Logo, Centenary typography, Motto, Progress)
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Brand Logo with elegant Gold-bordered Frame
                    AnimatedBuilder(
                      animation: _mainAnimController,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _crestFadeAnim.value,
                          child: Transform.scale(
                            scale: _crestScaleAnim.value,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(
                                  color: AppColors.heritageGold,
                                  width: 3.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFC9A24B).withAlpha(140),
                                    blurRadius: 26,
                                    spreadRadius: 3,
                                    offset: const Offset(0, 4),
                                  ),
                                  BoxShadow(
                                    color: Colors.black.withAlpha(160),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                'assets/branding/logo.png',
                                fit: BoxFit.cover,
                                errorBuilder: (ctx, err, stack) =>
                                    const BrandMark(size: 114, onDark: true),
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 22),

                    // Centenary Badge
                    AnimatedBuilder(
                      animation: _mainAnimController,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _textFadeAnim.value,
                          child: Transform.translate(
                            offset: Offset(0, _textSlideAnim.value * 0.7),
                            child: const CentenaryRibbon(compact: false),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // Title, Motto & Subtitle with smooth slide-up
                    AnimatedBuilder(
                      animation: _mainAnimController,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _textFadeAnim.value,
                          child: Transform.translate(
                            offset: Offset(0, _textSlideAnim.value),
                            child: Column(
                              children: [
                                // Institution Title
                                const Text(
                                  'IIT (ISM) DHANBAD',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    letterSpacing: 2.8,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 22,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 8,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Sanskrit Motto
                                const Text(
                                  'उत्तिष्ठत जाग्रत प्राप्य वरान्निबोधत',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFDFBA6B),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black54,
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Tagline
                                const Text(
                                  'Centenary Alumni Association • Welcome Home',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 13,
                                    letterSpacing: 0.6,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 38),

                    // Golden Progress Bar with pulse
                    AnimatedBuilder(
                      animation: _mainAnimController,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _textFadeAnim.value,
                          child: SizedBox(
                            width: 140,
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: _progressAnim.value,
                                    minHeight: 3.5,
                                    backgroundColor: Colors.white12,
                                    valueColor: const AlwaysStoppedAnimation<Color>(
                                      Color(0xFFC9A24B),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Connecting to IIT (ISM)...',
                                  style: TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 11,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
