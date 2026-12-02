import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';

/// Online / offline indicator with a gently pulsing dot.
class StatusPill extends StatefulWidget {
  const StatusPill({
    super.key,
    required this.online,
    this.label,
    this.trailing,
    this.compact = false,
  });

  final bool online;
  final String? label;
  final String? trailing;
  final bool compact;

  @override
  State<StatusPill> createState() => _StatusPillState();
}

class _StatusPillState extends State<StatusPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final color = widget.online
        ? AppColors.successOf(brightness)
        : AppColors.textSecondary(brightness);
    final text = widget.label ?? (widget.online ? 'Online' : 'Offline');

    final dot = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final pulse = reduceMotion
            ? 0.0
            : (0.5 - (0.5 - _controller.value).abs()) * 2;
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: widget.online && !reduceMotion
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35 * pulse),
                      blurRadius: 8,
                      spreadRadius: 2 * pulse,
                    ),
                  ]
                : null,
          ),
        );
      },
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 8 : 10,
        vertical: widget.compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          const SizedBox(width: 6),
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          if (widget.trailing != null) ...[
            const SizedBox(width: 8),
            Text(
              widget.trailing!,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: AppColors.textSecondary(brightness)),
            ),
          ],
        ],
      ),
    );
  }
}
