import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_theme.dart';
import 'pressable_scale.dart';

/// A frosted glass surface used across the app.
///
/// Set [blur] to false for repeated tiles inside long scroll views to keep the
/// frame budget healthy.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.radius = AppRadius.card,
    this.color,
    this.borderColor,
    this.blur = true,
    this.blurSigma = 18,
    this.showShadow = true,
    this.width,
    this.height,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final bool blur;
  final double blurSigma;
  final bool showShadow;
  final double? width;
  final double? height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final borderRadius = BorderRadius.circular(radius);

    final content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? tokens.glassFill,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor ?? tokens.glassBorder),
        boxShadow: showShadow ? tokens.softShadows : null,
      ),
      child: child,
    );

    Widget surface = content;
    if (blur) {
      surface = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }

    if (onTap != null) {
      surface = PressableScale(
        onTap: onTap,
        borderRadius: borderRadius,
        semanticLabel: semanticLabel,
        child: surface,
      );
    }

    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }

    return surface;
  }
}

/// Convenience gradient icon badge used in headers and insight cards.
class AccentBadge extends StatelessWidget {
  const AccentBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.iconSize = 20,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

/// Small helper to pick a readable colour for glass surfaces.
Color glassInk(BuildContext context) {
  final brightness = Theme.of(context).brightness;
  return AppColors.textPrimary(brightness);
}
