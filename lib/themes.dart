import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ✅ SecureScan Blue/White Theme — Light + Dark Modes
class SecureScanTheme {
  // ---------------- PRIMARY COLORS ----------------
  static const Color brandBlue = Color(0xFF0D1B2A); // dark blue
  static const Color brandGray = Color(0xFF4F5D75); // dark gray
  static const Color accentBlue = Color(0xFF006EFF); // vibrant accent
  static const Color white = Colors.white;
  static const Color black = Colors.black;

  // ---------------- TEXT STYLES ----------------

  /// Headings: Inter SemiBold, 22–24sp
  static TextStyle get headingLight => GoogleFonts.inter(
    fontWeight: FontWeight.w600,
    fontSize: 22,
    color: brandBlue,
  );

  static TextStyle get headingDark => GoogleFonts.inter(
    fontWeight: FontWeight.w600,
    fontSize: 22,
    color: white,
  );

  /// Body: Inter Regular, 14–16sp
  static TextStyle get bodyLight => GoogleFonts.inter(
    fontWeight: FontWeight.w400,
    fontSize: 15,
    color: brandGray,
  );

  static TextStyle get bodyDark => GoogleFonts.inter(
    fontWeight: FontWeight.w400,
    fontSize: 15,
    color: Colors.white70,
  );

  /// Buttons: Roboto Medium
  static TextStyle get buttonLight => GoogleFonts.roboto(
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    color: white,
  );

  static TextStyle get buttonDark => GoogleFonts.roboto(
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    color: white,
  );

  /// Onboarding Titles: Poppins SemiBold
  static TextStyle get onboardingTitleLight => GoogleFonts.poppins(
    fontWeight: FontWeight.w600,
    fontSize: 22,
    color: brandBlue,
  );

  static TextStyle get onboardingTitleDark => GoogleFonts.poppins(
    fontWeight: FontWeight.w600,
    fontSize: 22,
    color: white,
  );

  // ---------------- LIGHT THEME ----------------
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: white,
    primaryColor: accentBlue,
    appBarTheme: const AppBarTheme(
      backgroundColor: white,
      elevation: 0,
      iconTheme: IconThemeData(color: brandBlue),
      titleTextStyle: TextStyle(
        color: brandBlue,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    textTheme: TextTheme(
      headlineLarge: headingLight.copyWith(fontSize: 24),
      headlineMedium: headingLight,
      headlineSmall: headingLight.copyWith(fontSize: 20),
      bodyLarge: bodyLight,
      bodyMedium: bodyLight.copyWith(fontSize: 14),
      labelLarge: buttonLight,
      titleLarge: onboardingTitleLight,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accentBlue,
        textStyle: buttonLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accentBlue,
        textStyle: buttonLight,
      ),
    ),
  );

  // ---------------- DARK THEME ----------------
  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0D1117), // near-black background
    primaryColor: accentBlue,
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0D1117),
      elevation: 0,
      iconTheme: IconThemeData(color: white),
      titleTextStyle: TextStyle(
        color: white,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    textTheme: TextTheme(
      headlineLarge: headingDark.copyWith(fontSize: 24),
      headlineMedium: headingDark,
      headlineSmall: headingDark.copyWith(fontSize: 20),
      bodyLarge: bodyDark,
      bodyMedium: bodyDark.copyWith(fontSize: 14),
      labelLarge: buttonDark,
      titleLarge: onboardingTitleDark,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accentBlue,
        textStyle: buttonDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accentBlue,
        textStyle: buttonDark,
      ),
    ),
  );
}