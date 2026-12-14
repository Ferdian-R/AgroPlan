import 'package:flutter/material.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';

class FloatingNavItem {
  const FloatingNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  final int currentIndex;
  final List<FloatingNavItem> items;
  final ValueChanged<int> onTap;

  static const double _barHeight = 64.0;
  static const double _bubbleSize = 52.0;
  static const double _bubbleElevation = 28.0;
  static const double _barRadius = 24.0;
  static const double _barMarginH = 16.0;
  static const double _barMarginBottom = 12.0;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return SizedBox(
      height: _barHeight + _bubbleElevation / 2 + _barMarginBottom + bottomPad,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: _barMarginH,
            right: _barMarginH,
            bottom: _barMarginBottom + bottomPad,
            child: Container(
              height: _barHeight,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(_barRadius),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: List.generate(items.length, (index) {
                  return Expanded(
                    child: _NavItemCell(
                      item: items[index],
                      isActive: index == currentIndex,
                      onTap: () => onTap(index),
                      bubbleSize: _bubbleSize,
                      bubbleElevation: _bubbleElevation,
                      barHeight: _barHeight,
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItemCell extends StatelessWidget {
  const _NavItemCell({
    required this.item,
    required this.isActive,
    required this.onTap,
    required this.bubbleSize,
    required this.bubbleElevation,
    required this.barHeight,
  });

  final FloatingNavItem item;
  final bool isActive;
  final VoidCallback onTap;
  final double bubbleSize;
  final double bubbleElevation;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: barHeight + bubbleElevation / 2,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            if (!isActive)
              Positioned(
                bottom: 0,
                child: SizedBox(
                  height: barHeight,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 22,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.65),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (isActive)
              Positioned(
                bottom: barHeight / 2 - bubbleSize / 2 + bubbleElevation / 2,
                child: _FloatingBubble(
                  item: item,
                  size: bubbleSize,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FloatingBubble extends StatelessWidget {
  const _FloatingBubble({
    required this.item,
    required this.size,
  });

  final FloatingNavItem item;
  final double size;

  static const Color _bubbleColor = Color(0xFFF9F6ED);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _bubbleColor,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 12,
            spreadRadius: 1,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        item.activeIcon,
        size: 24,
        color: AppColors.primary,
      ),
    );
  }
}
