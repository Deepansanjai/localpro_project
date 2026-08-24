import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'design_tokens.dart';

class LocalProTheme {
  LocalProTheme._();

  static ThemeData get lightTheme {
    final baseText = GoogleFonts.interTextTheme();
    final headlineText = GoogleFonts.plusJakartaSansTextTheme();

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: LocalProColors.surface,
      colorScheme: const ColorScheme.light(
        primary: LocalProColors.primary,
        onPrimary: Colors.white,
        primaryContainer: LocalProColors.primaryContainer,
        onPrimaryContainer: LocalProColors.onPrimaryContainer,
        surface: LocalProColors.surface,
        onSurface: LocalProColors.onSurface,
        onSurfaceVariant: LocalProColors.onSurfaceVariant,
        error: LocalProColors.error,
        errorContainer: LocalProColors.errorContainer,
        onErrorContainer: LocalProColors.onErrorContainer,
        outline: LocalProColors.outline,
        outlineVariant: LocalProColors.outlineVariant,
      ),
      textTheme: baseText.copyWith(
        displayLarge: headlineText.displayLarge?.copyWith(
          fontSize: 48,
          height: 56 / 48,
          fontWeight: FontWeight.bold,
          color: LocalProColors.onSurface,
        ),
        headlineLarge: headlineText.headlineLarge?.copyWith(
          fontSize: 32,
          height: 40 / 32,
          fontWeight: FontWeight.bold,
          color: LocalProColors.onSurface,
        ),
        headlineMedium: headlineText.headlineMedium?.copyWith(
          fontSize: 24,
          height: 32 / 24,
          fontWeight: FontWeight.w600,
          color: LocalProColors.primary,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontSize: 20,
          height: 28 / 20,
          fontWeight: FontWeight.w600,
          color: LocalProColors.onSurface,
        ),
        bodyLarge: baseText.bodyLarge?.copyWith(
          fontSize: 16,
          height: 24 / 16,
          fontWeight: FontWeight.normal,
          color: LocalProColors.onSurface,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 14,
          height: 20 / 14,
          fontWeight: FontWeight.normal,
          color: LocalProColors.onSurfaceVariant,
        ),
        labelLarge: baseText.labelLarge?.copyWith(
          fontSize: 14,
          height: 20 / 14,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: baseText.labelSmall?.copyWith(
          fontSize: 12,
          height: 16 / 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: LocalProColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        iconTheme: IconThemeData(color: LocalProColors.primary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: LocalProColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LocalProRadii.lg),
          side: const BorderSide(color: LocalProColors.surfaceContainerHighest),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: LocalProColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LocalProRadii.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: LocalProColors.primary,
          side: const BorderSide(color: LocalProColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LocalProRadii.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LocalProColors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LocalProRadii.pill),
          borderSide: const BorderSide(color: LocalProColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LocalProRadii.pill),
          borderSide: const BorderSide(color: LocalProColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LocalProRadii.pill),
          borderSide: const BorderSide(color: LocalProColors.primary, width: 1.5),
        ),
      ),
    );
  }
}
