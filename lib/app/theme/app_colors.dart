import 'package:flutter/material.dart';

/// Centralized Human-Psychology & WCAG 2.1 Verified Design Tokens for SKAVIA.
///
/// Palette Identity:
/// Taken from the emblem: royal, blue, sea, mint, and a deep ink for text.
/// - Action blue (#0145C9 light / #6AA5FF dark)
/// - Royal (#0134AB) for branded surfaces
/// - Deep sea (#086A8C light / #4CC9E6 dark) for SKAVIA AI, Business & Organization
/// - Operational Teal (#0F766E light / #25C9B3 dark) for KYC verification & active availability
/// - Clean White & Cool Slate Neutrals (#FFFFFF / #F8FAFC light, #070A11 / #0E1424 dark)
abstract class AppColors {
  // Primary Trust Blue Hierarchy
  static const Color primaryBlue = Color(0xFF0145C9);
  static const Color primaryPressed = Color(0xFF0134AB);
  static const Color primaryRoyal = Color(0xFF0134AB);
  static const Color primaryDeep = ink;

  /// The two ends of the logo beyond royal: deep ink and the arrow's mint.
  static const Color ink = Color(0xFF04133F);
  static const Color mint = Color(0xFF15E7CA);
  static const Color primaryContainerLight = Color(0xFFE4EFFD);
  static const Color onPrimaryContainerLight = Color(0xFF0134AB);

  // Backward-compatible primary aliases (mapped to WCAG AA Trust Blue)
  static const Color primarySky = primaryBlue;
  static const Color primary = primaryBlue;
  static const Color primaryNavy = primaryRoyal;

  // Secondary: the logo's sea blue, deepened for text (AI, Business)
  static const Color secondaryViolet = Color(0xFF086A8C);
  static const Color secondaryVioletDeep = Color(0xFF06526E);
  static const Color secondaryContainerLight = Color(0xFFE3F5FA);
  static const Color onSecondaryContainerLight = Color(0xFF05465E);

  // Tertiary Operational Teal (KYC Verified, Live Online Status)
  static const Color tertiaryTeal = Color(0xFF0F766E);
  static const Color tertiaryContainerLight = Color(0xFFF0FDFA);
  static const Color onTertiaryContainerLight = Color(0xFF115E59);

  // Legacy accent aliases migrated safely to accessible semantic tokens
  static const Color accentAqua = tertiaryTeal;
  static const Color accentAquaSoft = tertiaryContainerLight;
  static const Color accentPeach = Color(
    0xFFB45309,
  ); // Accessible warm amber-bronze (5.02:1 with white)
  static const Color accentCoral = Color(0xFF92400E);
  static const Color accentPeachSoft = Color(0xFFFFFBEB);
  static const Color accent = tertiaryTeal;

  // Light Backgrounds & Surfaces (88% Clean White / Cool Slate)
  static const Color canvasBlue = primaryBlue;
  static const Color sheetSurface = Color(0xFFFFFFFF);
  static const Color sheetSurfaceSubtle = Color(0xFFF3F7FD);
  static const Color surfaceTintedLight = Color(0xFFEAF1FB);
  static const Color cardBlueTint = primaryContainerLight;
  static const Color cardPeachTint = accentPeachSoft;
  static const Color cardVioletTint = secondaryContainerLight;
  static const Color sheetBackground = sheetSurface;
  static const Color surfaceVariant = sheetSurfaceSubtle;

  // Typography Ink Hierarchy (Bengali + Latin WCAG AA/AAA)
  static const Color textDark = Color(0xFF071433); // 17.85:1 on white
  static const Color textMedium = Color(0xFF42506E); // 7.58:1 on white
  static const Color textTertiary = Color(
    0xFF52607F,
  ); // 6.40:1 on white, 5.66:1 on tinted
  static const Color textMuted = textTertiary;
  static const Color textDisabled = Color(0xFF94A3B8);
  static const Color textLight = Color(0xFFFFFFFF);
  static const Color textPrimary = textDark;
  static const Color textSecondary = textMedium;

  // Functional Borders & Dividers
  static const Color borderLight = Color(0xFFDCE5F2);
  static const Color borderSubtle = Color(0xFFEAF1FB);
  static const Color borderInteractive = Color(
    0xFF8592A6,
  ); // 3.15:1 on white (WCAG 1.4.11)
  static const Color borderDarkOutline = Color(0xFF243247);
  static const Color borderDarkInteractive = Color(
    0xFF64748B,
  ); // 3.43:1 on dark card

  // Semantic Status Colors (Light Solid & Containers — all >= 5.0:1)
  static const Color success = Color(0xFF15803D);
  static const Color successContainerLight = Color(0xFFF0FDF4);
  static const Color onSuccessContainerLight = Color(0xFF166534);

  static const Color warning = Color(0xFFB45309);
  static const Color warningContainerLight = Color(0xFFFFFBEB);
  static const Color onWarningContainerLight = Color(0xFF92400E);

  static const Color error = Color(0xFFB91C1C);
  static const Color errorContainerLight = Color(0xFFFEF2F2);
  static const Color onErrorContainerLight = Color(0xFF991B1B);

  static const Color info = Color(0xFF0369A1);
  static const Color infoContainerLight = Color(0xFFF0F9FF);
  static const Color onInfoContainerLight = Color(0xFF075985);

  static const Color statusActive = success;
  static const Color statusCancelled = error;
  static const Color successGreen = success;
  static const Color errorRed = error;
  static const Color warningAmber = warning;

  // Subtle Brand Gradients (kept minimal for auth canvas & brand marks only)
  static const LinearGradient skyCanvasGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [primaryBlue, primaryRoyal],
  );

  static const LinearGradient logoRoyalGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryRoyal, primaryBlue],
  );

  static const LinearGradient peachStatGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
  );

  static const LinearGradient blueStatGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
  );
}
