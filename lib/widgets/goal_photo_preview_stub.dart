import 'package:material_ui/material_ui.dart';

class GoalPhotoPreview extends StatelessWidget {
  const GoalPhotoPreview({
    super.key,
    required this.photoPath,
    required this.fallbackIcon,
    required this.iconColor,
  });

  final String? photoPath;
  final IconData fallbackIcon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Icon(fallbackIcon, color: iconColor, size: 22);
  }
}
