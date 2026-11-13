import 'package:flutter/material.dart';

class SuperitemVisualCard extends StatelessWidget {
  final String label;
  final String icon;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const SuperitemVisualCard({
    super.key,
    required this.label,
    required this.icon,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final primary = theme.primaryColor;
    final cardBg = isSelected
        ? (isDark ? const Color(0xFF4F46E5) : primary.withValues(alpha: 0.15))
        : (isDark ? const Color(0xFF1E293B) : Colors.white);

    final borderColor = isSelected
        ? (isDark ? const Color(0xFFA5B4FC) : primary)
        : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));

    final titleColor = isSelected
        ? Colors.white
        : (isDark ? Colors.grey[200] : const Color(0xFF1E293B));

    final countColor = isSelected
        ? (isDark ? const Color(0xFFE0E7FF) : primary)
        : (isDark ? Colors.grey[400] : Colors.grey[600]);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: isSelected ? (isDark ? 3.0 : 2.5) : 1.2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: isDark ? const Color(0xFF818CF8).withValues(alpha: 0.65) : primary.withValues(alpha: 0.25),
                    blurRadius: 10,
                    spreadRadius: isDark ? 2 : 0,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    icon,
                    style: const TextStyle(fontSize: 24, height: 1.1),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: countColor,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFFA5B4FC) : primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check,
                    size: 9,
                    color: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
