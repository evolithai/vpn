import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Shared Liquid Glass presets and branding widgets for EvolithVPN.
abstract final class EvolithGlass {
  /// Global theme defaults passed to [LiquidGlassWidgets.wrap].
  static final GlassThemeData themeData = GlassThemeData(
    light: GlassThemeVariant(
      settings: GlassThemeSettings(
        blur: 14,
        thickness: 22,
        glassColor: const Color(0x88FFFFFF),
        refractiveIndex: 1.2,
        saturation: 1.35,
        lightIntensity: 0.9,
        ambientStrength: 0.18,
        chromaticAberration: 0.015,
      ),
    ),
    dark: GlassThemeVariant(
      settings: GlassThemeSettings(
        blur: 16,
        thickness: 24,
        glassColor: const Color(0x52181B24),
        refractiveIndex: 1.22,
        saturation: 1.3,
        lightIntensity: 0.85,
        ambientStrength: 0.10,
        chromaticAberration: 0.015,
      ),
    ),
  );

  /// Frosted, refractive settings for cards and panels.
  static LiquidGlassSettings cardSettings({required bool dark}) {
    final android = Platform.isAndroid;
    return LiquidGlassSettings(
      blur: android ? (dark ? 10 : 8) : (dark ? 20 : 14),
      thickness: android ? 12 : (dark ? 18 : 20),
      glassColor: dark
          ? const Color(0x70131620)
          : const Color(0xA6FFFFFF),
      refractiveIndex: android ? 1.08 : 1.15,
      saturation: dark ? 1.18 : 1.32,
      lightIntensity: dark ? 0.14 : 0.85,
      ambientStrength: dark ? 0.02 : 0.16,
      chromaticAberration: android ? 0 : (dark ? 0.004 : 0.01),
      shadow: [
        BoxShadow(
          color: dark
              ? Colors.black.withValues(alpha: 0.45)
              : const Color(0xFF1F2430).withValues(alpha: 0.07),
          blurRadius: android ? 14 : (dark ? 20 : 18),
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  /// Crisp capsule settings for floating pills and the bottom navigation bar.
  static LiquidGlassSettings pillSettings({
    required bool dark,
    Color? tint,
  }) {
    final android = Platform.isAndroid;
    return LiquidGlassSettings(
      blur: android ? (dark ? 12 : 10) : (dark ? 22 : 16),
      thickness: android ? 14 : (dark ? 18 : 24),
      glassColor: tint ??
          (dark ? const Color(0x9610131B) : const Color(0xBDFFFFFF)),
      refractiveIndex: android ? 1.10 : 1.18,
      saturation: dark ? 1.2 : 1.35,
      lightIntensity: dark ? 0.16 : 0.9,
      ambientStrength: dark ? 0.03 : 0.18,
      chromaticAberration: android ? 0 : (dark ? 0.006 : 0.014),
      shadow: [
        BoxShadow(
          color: dark
              ? Colors.black.withValues(alpha: 0.50)
              : const Color(0xFF1E2433).withValues(alpha: 0.10),
          blurRadius: android ? 16 : 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  /// Luminous settings for the central VPN power orb.
  static LiquidGlassSettings orbSettings({
    required bool dark,
    Color? accent,
  }) =>
      LiquidGlassSettings(
        blur: 18,
        thickness: 30,
        glassColor: accent != null
            ? accent.withValues(alpha: dark ? 0.18 : 0.14)
            : (dark ? const Color(0x5C191C26) : const Color(0xB8FFFFFF)),
        refractiveIndex: 1.28,
        saturation: 1.4,
        lightIntensity: 1.0,
        ambientStrength: dark ? 0.15 : 0.22,
        chromaticAberration: 0.02,
      );
}

/// Evolith SVG emblem for the central VPN power orb, adapting to theme and
/// connection state.
class EvolithEmblem extends StatelessWidget {
  const EvolithEmblem({
    super.key,
    required this.size,
    required this.color,
    this.active = false,
  });

  final double size;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedScale(
      scale: active ? 1.04 : 0.94,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: active ? 1.0 : 0.78,
        duration: const Duration(milliseconds: 350),
        child: SvgPicture.asset(
          dark
              ? 'assets/evolith_logo_dark.svg'
              : 'assets/evolith_logo_light.svg',
          width: size * 0.72,
          height: size * 0.72,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
