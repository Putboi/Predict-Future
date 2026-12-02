import 'package:flutter/material.dart';

import '../../app/theme/app_typography.dart';

/// Animates a numeric value towards [value] using tabular figures so the
/// layout does not jitter while counting.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    this.style,
    this.formatter,
    this.duration = const Duration(milliseconds: 600),
    this.curve = Curves.easeOutCubic,
    this.textAlign,
    this.maxLines,
  });

  final double value;
  final TextStyle? style;
  final String Function(double value)? formatter;
  final Duration duration;
  final Curve curve;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final resolvedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: AppTypography.tabular,
    );
    final safeValue = value.isFinite ? value : 0.0;

    if (reduceMotion) {
      return Text(
        (formatter ?? _defaultFormatter)(safeValue),
        style: resolvedStyle,
        textAlign: textAlign,
        maxLines: maxLines,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: safeValue),
      duration: duration,
      curve: curve,
      builder: (context, animated, _) {
        return Text(
          (formatter ?? _defaultFormatter)(animated),
          style: resolvedStyle,
          textAlign: textAlign,
          maxLines: maxLines,
        );
      },
    );
  }

  static String _defaultFormatter(double value) => value.toStringAsFixed(0);
}
