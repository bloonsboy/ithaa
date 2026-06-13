import 'package:flutter/material.dart';
import 'app_theme.dart';

/// ============================================================================
/// COMPONENTES UI RÉUTILISABLES - Styles modernes inspirés du design système
/// ============================================================================

/// === CARDS ÉLÉGANTES ===

/// Card avec gradient et bordure subtile
class GradientCard extends StatelessWidget {
  final Widget child;
  final Gradient? gradient;
  final EdgeInsets padding;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  const GradientCard({
    super.key,
    required this.child,
    this.gradient,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.onTap,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = backgroundColor ??
        (theme.brightness == Brightness.dark
            ? AppColors.darkBgTertiary
            : AppColors.cardLight);

    Widget content = Container(
      decoration: BoxDecoration(
        gradient: gradient,
        color: gradient == null ? bgColor : null,
        borderRadius: borderRadius,
        border: Border.all(
          color: gradient != null
              ? Colors.transparent
              : (theme.brightness == Brightness.dark
                  ? AppColors.accentSecondary.withValues(alpha: 0.1)
                  : Colors.grey.shade200),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              theme.brightness == Brightness.dark ? 0.3 : 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: padding,
      child: child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: content,
        ),
      );
    }

    return content;
  }
}

/// === SLIDERS & PROGRESS BARS ===

/// Slider moderne avec gradient et étiquettes
class ModernSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String? label;
  final Color? activeColor;
  final Color? inactiveColor;

  const ModernSlider({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 100,
    required this.onChanged,
    this.label,
    this.activeColor,
    this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: theme.textTheme.titleMedium?.copyWith(
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                activeColor ?? AppColors.accomplissement,
                activeColor ?? AppColors.accent,
              ],
            ),
          ),
          child: SliderTheme(
            data: theme.sliderTheme.copyWith(
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              trackHeight: 8,
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 12,
                elevation: 4,
              ),
              overlayColor: (activeColor ?? AppColors.accent).withOpacity(0.2),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${value.toStringAsFixed(0)}%',
          style: theme.textTheme.bodySmall?.copyWith(
            color: activeColor ?? AppColors.accent,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Progress bar avec gradient
class GradientProgressBar extends StatelessWidget {
  final double value;
  final double height;
  final Gradient? gradient;
  final BorderRadius borderRadius;
  final bool showLabel;

  const GradientProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.gradient,
    this.borderRadius = const BorderRadius.all(Radius.circular(100)),
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: borderRadius,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color:
                  isDark ? AppColors.darkBgSecondary : Colors.grey.shade200,
              borderRadius: borderRadius,
            ),
            child: Stack(
              children: [
                Container(
                  width: value,
                  decoration: BoxDecoration(
                    gradient: gradient ?? AppColors.gradientMulti,
                    borderRadius: borderRadius,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 8),
          Text(
            '${(value * 100).toStringAsFixed(0)}% complet',
            style: theme.textTheme.bodySmall?.copyWith(
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ],
    );
  }
}

/// === BUTTONS MODERNES ===

/// Bouton avec gradient
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final Gradient gradient;
  final Size? size;
  final TextStyle? textStyle;

  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.gradient = AppColors.gradientMulti,
    this.size,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: size?.width,
            height: size?.height ?? 56,
            child: Center(
              child: Text(
                label,
                style: textStyle ??
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icône circulaire colorée
class ColoredIconCircle extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final double iconSize;

  const ColoredIconCircle({
    super.key,
    required this.icon,
    required this.backgroundColor,
    this.iconColor = Colors.white,
    this.size = 56,
    this.iconSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: backgroundColor.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: iconColor,
        size: iconSize,
      ),
    );
  }
}

/// === BADGES & TAGS ===

/// Badge coloré avec icône
class PillarBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;

  const PillarBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withOpacity(0.2)
            : (isDark ? AppColors.darkBgTertiary : Colors.grey.shade100),
        border: Border.all(
          color: isSelected ? color : Colors.transparent,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// === HELPER EXTENSION ===

extension ColorExtension on Color {
  Color withAlpha(int alpha) {
    return Color.fromARGB(alpha, red, green, blue);
  }
}
