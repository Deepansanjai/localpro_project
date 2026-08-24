import 'package:flutter/material.dart';

/// LocalPro Design System Design Tokens extracted directly from Stitch UI/UX Specs.
class LocalProColors {
  LocalProColors._();

  static const Color primary = Color(0xFF000666);
  static const Color primaryContainer = Color(0xFF1A237E);
  static const Color onPrimaryContainer = Color(0xFF8690EE);
  static const Color primaryFixed = Color(0xFFE0E0FF);
  static const Color primaryFixedDim = Color(0xFFBDC2FF);
  static const Color onPrimaryFixed = Color(0xFF000767);
  
  static const Color surface = Color(0xFFFBF9F8);
  static const Color surfaceDim = Color(0xFFDCD9D9);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF5F3F3);
  static const Color surfaceContainer = Color(0xFFF0EDED);
  static const Color surfaceContainerHigh = Color(0xFFEAE8E7);
  static const Color surfaceContainerHighest = Color(0xFFE4E2E1);

  static const Color onSurface = Color(0xFF1B1C1C);
  static const Color onSurfaceVariant = Color(0xFF454652);
  static const Color outline = Color(0xFF767683);
  static const Color outlineVariant = Color(0xFFC6C5D4);

  static const Color tertiary = Color(0xFF002103);
  static const Color tertiaryContainer = Color(0xFF003909);
  static const Color tertiaryFixed = Color(0xFFA3F69C);
  static const Color tertiaryFixedDim = Color(0xFF88D982);
  static const Color onTertiaryFixedVariant = Color(0xFF005312);

  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);
  static const Color onError = Color(0xFFFFFFFF);
}

class LocalProRadii {
  LocalProRadii._();

  static const double sm = 4.0;
  static const double md = 8.0;
  static const double lg = 12.0;
  static const double xl = 16.0;
  static const double pill = 50.0;
}

class LocalProShadows {
  LocalProShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color.fromRGBO(26, 35, 126, 0.05),
      blurRadius: 4,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> elevatedCard = [
    BoxShadow(
      color: Color.fromRGBO(26, 35, 126, 0.08),
      blurRadius: 16,
      offset: Offset(0, 8),
    ),
  ];
}
