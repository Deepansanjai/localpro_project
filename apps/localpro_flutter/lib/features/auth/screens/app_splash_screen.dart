import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/widgets/localpro_logo.dart';

/// Production-grade animated Splash Screen for LocalPro.
/// Shows logo mascot, brand slogan, and smooth loading animation
/// before automatically navigating to the main app/login screen.
class AppSplashScreen extends StatefulWidget {
  final VoidCallback onFinish;
  final Duration displayDuration;

  const AppSplashScreen({
    super.key,
    required this.onFinish,
    this.displayDuration = const Duration(milliseconds: 2600),
  });

  @override
  State<AppSplashScreen> createState() => _AppSplashScreenState();
}

class _AppSplashScreenState extends State<AppSplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  Timer? _navigationTimer;
  double _loadingProgress = 0.0;
  Timer? _progressTimer;

  @override
  void initState() {
    super.initState();

    // 1. Entrance Animations setup
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();

    // 2. Simulated progress bar animation
    const progressInterval = Duration(milliseconds: 40);
    final totalSteps = widget.displayDuration.inMilliseconds / progressInterval.inMilliseconds;
    _progressTimer = Timer.periodic(progressInterval, (timer) {
      if (mounted) {
        setState(() {
          _loadingProgress += (1.0 / totalSteps);
          if (_loadingProgress > 1.0) _loadingProgress = 1.0;
        });
      }
    });

    // 3. Auto-redirect timer
    _navigationTimer = Timer(widget.displayDuration, () {
      if (mounted) {
        widget.onFinish();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _navigationTimer?.cancel();
    _progressTimer?.cancel();
    super.dispose();
  }

  void _skipSplash() {
    _navigationTimer?.cancel();
    _progressTimer?.cancel();
    widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        onTap: _skipSplash,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            // Background subtle gradient circles
            Positioned(
              top: -80,
              right: -80,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0B1953).withValues(alpha: 0.04),
                ),
              ),
            ),
            Positioned(
              bottom: -100,
              left: -80,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1E40AF).withValues(alpha: 0.04),
                ),
              ),
            ),

            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(flex: 3),

                      // Animated Logo Container
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF0B1953).withValues(alpha: 0.12),
                                      blurRadius: 36,
                                      spreadRadius: 4,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: const LocalProLogo(
                                  size: 100,
                                  showText: false,
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'LocalPro',
                                style: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0B1953),
                                  letterSpacing: -1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFFDBEAFE)),
                                ),
                                child: const Text(
                                  'HYPERLOCAL PROFESSIONAL MARKETPLACE',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1E40AF),
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Slogan Subtitle
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: const Text(
                          'Connecting you with verified local experts in minutes.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF64748B),
                            height: 1.4,
                          ),
                        ),
                      ),

                      const Spacer(flex: 3),

                      // Progress Bar & Loading Text
                      Column(
                        children: [
                          SizedBox(
                            width: 180,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: _loadingProgress,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0B1953)),
                                minHeight: 4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Tap anywhere to skip',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
