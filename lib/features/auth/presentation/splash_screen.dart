import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants.dart';
import '../../../app/theme/app_radius.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/widgets/weather_background.dart';

class _SplashWeatherStage {
  const _SplashWeatherStage({
    required this.condition,
    required this.label,
    required this.glowColor,
  });

  final WeatherCondition condition;
  final String label;
  final Color glowColor;
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const List<_SplashWeatherStage> _stages = [
    _SplashWeatherStage(
      condition: WeatherCondition.sunny,
      label: 'Cerah & Panas',
      glowColor: Color(0xFFFBBF24),
    ),
    _SplashWeatherStage(
      condition: WeatherCondition.partlyCloudy,
      label: 'Cerah Berawan',
      glowColor: Color(0xFF38BDF8),
    ),
    _SplashWeatherStage(
      condition: WeatherCondition.cloudy,
      label: 'Mendung',
      glowColor: Color(0xFF94A3B8),
    ),
    _SplashWeatherStage(
      condition: WeatherCondition.rain,
      label: 'Hujan',
      glowColor: Color(0xFF60A5FA),
    ),
    _SplashWeatherStage(
      condition: WeatherCondition.nightClear,
      label: 'Malam Cerah',
      glowColor: Color(0xFF818CF8),
    ),
  ];

  late final AnimationController _entryController;
  late final AnimationController _floatController;
  late final Animation<double> _entryFade;
  Timer? _stageTimer;
  Timer? _navTimer;
  int _stageIndex = 0;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _entryFade = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    // Transisi halus antar kondisi cuaca tiap 700 ms (ringan & natural 60 fps)
    _stageTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted) return;
      setState(() {
        _stageIndex = (_stageIndex + 1) % _stages.length;
      });
    });

    _navTimer = Timer(AppConstants.splashDuration, () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _stageTimer?.cancel();
    _navTimer?.cancel();
    _entryController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stage = _stages[_stageIndex];
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Scaffold(
      body: WeatherBackground(
        condition: stage.condition,
        isNight: stage.condition.isNight,
        child: SafeArea(
          child: FadeTransition(
            opacity: _entryFade,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 24),
                  // Brand pill di bagian atas dengan logo Predict Future
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset(
                            'assets/images/app_logo.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConstants.appName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              shadows: const [
                                Shadow(color: Colors.black26, blurRadius: 8),
                              ],
                            ),
                          ),
                          Text(
                            AppConstants.appTagline,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Ikon cuaca utama di tengah layar dengan transisi smooth & float
                  AnimatedBuilder(
                    animation: _floatController,
                    builder: (context, child) {
                      final dy = reduceMotion
                          ? 0.0
                          : math.sin(_floatController.value * 2 * math.pi) * 6;
                      return Transform.translate(
                        offset: Offset(0, dy),
                        child: child,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 620),
                      curve: Curves.easeInOutCubic,
                      width: 152,
                      height: 152,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            stage.glowColor.withValues(alpha: 0.42),
                            Colors.white.withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0.04),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.42),
                          width: 1.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: stage.glowColor.withValues(alpha: 0.36),
                            blurRadius: 42,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 500),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            final scale = Tween<double>(
                              begin: 0.76,
                              end: 1.0,
                            ).animate(animation);
                            final rotate = Tween<double>(
                              begin: -0.05,
                              end: 0.0,
                            ).animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: scale,
                                child: RotationTransition(
                                  turns: rotate,
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: Icon(
                            weatherIcon(stage.condition),
                            key: ValueKey<WeatherCondition>(stage.condition),
                            size: 82,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.24),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  // Pill label kondisi cuaca aktif
                  AnimatedSwitcher(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.25),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Container(
                      key: ValueKey<String>(stage.label),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Text(
                        stage.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Dot indicator kondisi cuaca
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _stages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _stageIndex ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: i == _stageIndex ? 0.95 : 0.38,
                            ),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  // Smooth linear loading bar
                  SizedBox(
                    width: 180,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Menyiapkan sensor ESP32 & model AI...',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.86),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'v${AppConstants.appVersion}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
