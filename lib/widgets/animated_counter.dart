import 'package:material_ui/material_ui.dart';
import '../core/utils/formatters.dart';

/// Smoothly animates integer rupee totals whenever [value] changes.
class AnimatedRupeeText extends StatelessWidget {
  const AnimatedRupeeText({
    super.key,
    required this.value,
    required this.style,
  });

  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          AppFormatters.formatRupees(animatedValue),
          style: style,
        );
      },
    );
  }
}
