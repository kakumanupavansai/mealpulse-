import 'package:flutter/material.dart';

/// Animated shimmer placeholder used during loading states.
/// Pure Flutter — no external shimmer package required.
class ShimmerWidget extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;
  final Widget? child;

  const ShimmerWidget({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 12,
    this.child,
  });

  /// Rectangular shimmer block.
  const ShimmerWidget.rect({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 12,
  }) : child = null;

  /// Circular shimmer (avatar-style).
  const ShimmerWidget.circle({super.key, required double size})
      : width = size,
        height = size,
        borderRadius = size / 2,
        child = null;

  @override
  State<ShimmerWidget> createState() => _ShimmerWidgetState();
}

class _ShimmerWidgetState extends State<ShimmerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _anim = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.linear),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB);
    final highlight = isDark ? const Color(0xFF4B5563) : const Color(0xFFF9FAFB);

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(_anim.value - 1, 0),
              end: Alignment(_anim.value, 0),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
          child: widget.child,
        );
      },
    );
  }
}

/// A full meal-card shimmer skeleton for the loading state.
class MealCardSkeleton extends StatelessWidget {
  const MealCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          // Header
          ShimmerWidget(width: double.infinity, height: 64, borderRadius: 18),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerWidget.rect(width: 180, height: 14),
                const SizedBox(height: 8),
                ShimmerWidget.rect(width: 140, height: 12),
                const SizedBox(height: 6),
                ShimmerWidget.rect(width: 160, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
