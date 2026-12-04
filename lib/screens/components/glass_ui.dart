import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Shared frosted-glass tokens used by app chrome and content surfaces.
@immutable
class AppGlassTheme extends ThemeExtension<AppGlassTheme> {
  final String code;
  final bool enabled;
  final double blurSigma;
  final Color baseColor;
  final Color surfaceColor;
  final Color chromeColor;
  final Color borderColor;
  final Color shadowColor;
  final Color glowPrimary;
  final Color glowSecondary;
  final List<Color> backdropColors;

  const AppGlassTheme({
    required this.code,
    required this.enabled,
    required this.blurSigma,
    required this.baseColor,
    required this.surfaceColor,
    required this.chromeColor,
    required this.borderColor,
    required this.shadowColor,
    required this.glowPrimary,
    required this.glowSecondary,
    required this.backdropColors,
  });

  @override
  AppGlassTheme copyWith({
    String? code,
    bool? enabled,
    double? blurSigma,
    Color? baseColor,
    Color? surfaceColor,
    Color? chromeColor,
    Color? borderColor,
    Color? shadowColor,
    Color? glowPrimary,
    Color? glowSecondary,
    List<Color>? backdropColors,
  }) {
    return AppGlassTheme(
      code: code ?? this.code,
      enabled: enabled ?? this.enabled,
      blurSigma: blurSigma ?? this.blurSigma,
      baseColor: baseColor ?? this.baseColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      chromeColor: chromeColor ?? this.chromeColor,
      borderColor: borderColor ?? this.borderColor,
      shadowColor: shadowColor ?? this.shadowColor,
      glowPrimary: glowPrimary ?? this.glowPrimary,
      glowSecondary: glowSecondary ?? this.glowSecondary,
      backdropColors: backdropColors ?? this.backdropColors,
    );
  }

  @override
  AppGlassTheme lerp(covariant AppGlassTheme? other, double t) {
    if (other == null) return this;
    return AppGlassTheme(
      code: t < .5 ? code : other.code,
      enabled: t < .5 ? enabled : other.enabled,
      blurSigma: blurSigma + (other.blurSigma - blurSigma) * t,
      baseColor: Color.lerp(baseColor, other.baseColor, t)!,
      surfaceColor: Color.lerp(surfaceColor, other.surfaceColor, t)!,
      chromeColor: Color.lerp(chromeColor, other.chromeColor, t)!,
      borderColor: Color.lerp(borderColor, other.borderColor, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      glowPrimary: Color.lerp(glowPrimary, other.glowPrimary, t)!,
      glowSecondary: Color.lerp(glowSecondary, other.glowSecondary, t)!,
      backdropColors: List<Color>.generate(
        backdropColors.length,
        (index) => Color.lerp(
          backdropColors[index],
          other.backdropColors[index % other.backdropColors.length],
          t,
        )!,
        growable: false,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppGlassTheme &&
        other.code == code &&
        other.enabled == enabled &&
        other.blurSigma == blurSigma &&
        other.baseColor == baseColor &&
        other.surfaceColor == surfaceColor &&
        other.chromeColor == chromeColor &&
        other.borderColor == borderColor &&
        other.shadowColor == shadowColor &&
        other.glowPrimary == glowPrimary &&
        other.glowSecondary == glowSecondary &&
        listEquals(other.backdropColors, backdropColors);
  }

  @override
  int get hashCode => Object.hash(
        code,
        enabled,
        blurSigma,
        baseColor,
        surfaceColor,
        chromeColor,
        borderColor,
        shadowColor,
        glowPrimary,
        glowSecondary,
        Object.hashAll(backdropColors),
      );
}

class GlassThemeBackdrop extends StatelessWidget {
  final Widget child;

  const GlassThemeBackdrop({required this.child, Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).extension<AppGlassTheme>();
    if (glass == null || !glass.enabled) return child;
    return ColoredBox(
      color: glass.baseColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: glass.backdropColors,
              ),
            ),
          ),
          Positioned(
            top: -150,
            right: -90,
            child: IgnorePointer(
              child: _GlassGlow(color: glass.glowPrimary, size: 360),
            ),
          ),
          Positioned(
            left: -130,
            bottom: -190,
            child: IgnorePointer(
              child: _GlassGlow(color: glass.glowSecondary, size: 420),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _GlassGlow extends StatelessWidget {
  final Color color;
  final double size;

  const _GlassGlow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class GlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Gradient? gradient;
  final Color? color;
  final Border? border;
  final List<BoxShadow>? boxShadow;

  const GlassSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.gradient,
    this.color,
    this.border,
    this.boxShadow,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final glass = theme.extension<AppGlassTheme>();
    final glassEnabled = glass?.enabled == true;
    final effectiveColor =
        color ?? glass?.surfaceColor ?? scheme.surfaceContainerLow;
    final effectiveBorder = border ??
        Border.all(
          color: glass?.borderColor ??
              scheme.outlineVariant.withValues(alpha: .55),
        );
    final effectiveShadows = boxShadow ??
        [
          BoxShadow(
            color: glass?.shadowColor ??
                Colors.black.withValues(
                  alpha: theme.brightness == Brightness.dark ? .16 : .055,
                ),
            blurRadius: glassEnabled ? 24 : 22,
            offset: const Offset(0, 9),
          ),
        ];

    Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        color: effectiveColor,
        gradient: gradient,
        border: effectiveBorder,
      ),
      child: Padding(padding: padding, child: child),
    );
    if (glassEnabled) {
      panel = BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: glass!.blurSigma,
          sigmaY: glass.blurSigma,
        ),
        child: panel,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: effectiveShadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: panel,
      ),
    );
  }
}
