import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';
import 'package:agroplan/ui/core/theme/app_spacing.dart';
import 'package:agroplan/ui/core/theme/app_text_styles.dart';

enum StatusChipVariant {
  green,
  grey,
}

class StatusChip extends StatelessWidget {
  final String label;
  final StatusChipVariant variant;

  const StatusChip({
    super.key,
    required this.label,
    this.variant = StatusChipVariant.green,
  });

  @override
  Widget build(BuildContext context) {
    final isGreen = variant == StatusChipVariant.green;
    final bgColor = isGreen ? AppColors.chipGreenBg : AppColors.chipGreyBg;
    final textColor = isGreen ? AppColors.chipGreenText : AppColors.chipGreyText;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.p8,
        vertical: AppSpacing.p4,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
      ),
      child: Text(
        label,
        style: AppTextStyles.chipText.copyWith(color: textColor),
      ),
    );
  }
}
