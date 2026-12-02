import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_gradients.dart';
import '../models/enums.dart';

/// Full-screen atmospheric background that transitions between weather
/// gradients and adds lightweight particles (rain, stars, sun glow, clouds).
class WeatherBackground extends StatefulWidget {
  const WeatherBackground({
    super.key,
    required this.condition,
    this.isNight = false,
    this.child,
    this.animate = true,
  });

  final WeatherCondition condition;
  final bool isNight;
  final Widget? child;
  final bool animate;

  @override
  State<WeatherBackground> createState() => _WeatherBackgroundState();
}

class _WeatherBackgroundState extends State<WeatherBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion || !widget.animate) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _night => widget.isNight || widget.condition.isNight;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final gradient = WeatherGradients.of(
      widget.condition,
      isNight: _night,
      brightness: brightness,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: reduceMotion ? Duration.zero : WeatherGradients.transition,
          curve: WeatherGradients.curve,
          decoration: BoxDecoration(gradient: gradient),
        ),
        if (!reduceMotion)
          RepaintBoundary(
            child: CustomPaint(
              painter: _WeatherParticlesPainter(
                condition: widget.condition,
                isNight: _night,
                isDark: brightness == Brightness.dark,
                animation: _controller,
              ),
            ),
          ),
        if (brightness == Brightness.dark)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.12),
                  Colors.black.withValues(alpha: 0.28),
                ],
              ),
            ),
          ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _WeatherParticlesPainter extends CustomPainter {
  _WeatherParticlesPainter({
    required this.condition,
    required this.isNight,
    required this.isDark,
    required Animation<double> animation,
  }) : super(repaint: animation) {
    _animation = animation;
    final random = math.Random(7);
    _rain = List.generate(70, (_) {
      return _RainDrop(
        x: random.nextDouble(),
        y: random.nextDouble(),
        speed: 0.4 + random.nextDouble() * 0.9,
        length: 8 + random.nextDouble() * 18,
        opacity: 0.15 + random.nextDouble() * 0.3,
      );
    });
    _stars = List.generate(48, (_) {
      return _Star(
        x: random.nextDouble(),
        y: random.nextDouble() * 0.7,
        radius: 0.6 + random.nextDouble() * 1.4,
        phase: random.nextDouble() * math.pi * 2,
      );
    });
    _clouds = List.generate(3, (index) {
      return _Cloud(
        y: 0.12 + index * 0.14 + random.nextDouble() * 0.05,
        scale: 0.7 + random.nextDouble() * 0.8,
        speed: 0.2 + random.nextDouble() * 0.4,
        phase: random.nextDouble(),
      );
    });
  }

  final WeatherCondition condition;
  final bool isNight;
  final bool isDark;
  late final Animation<double> _animation;
  late final List<_RainDrop> _rain;
  late final List<_Star> _stars;
  late final List<_Cloud> _clouds;

  bool get _isRain =>
      condition == WeatherCondition.rain ||
      condition == WeatherCondition.heavyRain ||
      condition == WeatherCondition.thunderstorm;

  bool get _isCloudy =>
      condition == WeatherCondition.cloudy ||
      condition == WeatherCondition.partlyCloudy ||
      condition == WeatherCondition.nightCloudy;

  bool get _isSunny =>
      !isNight &&
      (condition == WeatherCondition.sunny ||
          condition == WeatherCondition.partlyCloudy);

  @override
  void paint(Canvas canvas, Size size) {
    final t = _animation.value;

    if (_isSunny) {
      final center = Offset(size.width * 0.82, size.height * 0.12);
      final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
      final radius = size.shortestSide * (0.28 + pulse * 0.04);
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.35),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, glow);
    }

    if (isNight) {
      final paint = Paint()..style = PaintingStyle.fill;
      for (final star in _stars) {
        final twinkle =
            0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * math.pi * 2 + star.phase));
        paint.color = Colors.white.withValues(alpha: 0.35 * twinkle);
        canvas.drawCircle(
          Offset(star.x * size.width, star.y * size.height),
          star.radius,
          paint,
        );
      }
    }

    if (_isCloudy) {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.06 : 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28);
      for (final cloud in _clouds) {
        final progress = (cloud.phase + t * cloud.speed) % 1.4 - 0.2;
        final center = Offset(progress * size.width, cloud.y * size.height);
        final radius = size.shortestSide * 0.22 * cloud.scale;
        canvas.drawOval(
          Rect.fromCenter(center: center, width: radius * 2.6, height: radius),
          paint,
        );
      }
    }

    if (_isRain) {
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.4;
      for (final drop in _rain) {
        final progress = (drop.y + t * drop.speed) % 1;
        final x = drop.x * size.width;
        final y = progress * size.height;
        paint.color = Colors.white.withValues(alpha: drop.opacity);
        canvas.drawLine(
          Offset(x, y),
          Offset(x - drop.length * 0.35, y + drop.length),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherParticlesPainter oldDelegate) {
    return oldDelegate.condition != condition ||
        oldDelegate.isNight != isNight ||
        oldDelegate.isDark != isDark;
  }
}

class _RainDrop {
  const _RainDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.length,
    required this.opacity,
  });

  final double x;
  final double y;
  final double speed;
  final double length;
  final double opacity;
}

class _Star {
  const _Star({
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
  });

  final double x;
  final double y;
  final double radius;
  final double phase;
}

class _Cloud {
  const _Cloud({
    required this.y,
    required this.scale,
    required this.speed,
    required this.phase,
  });

  final double y;
  final double scale;
  final double speed;
  final double phase;
}
