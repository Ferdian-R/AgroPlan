import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:agroplan/ui/core/theme/app_colors.dart';

/// Gaya tipografi AgroPlan berbasis Google Fonts (Inter & Plus Jakarta Sans).
class AppTextStyles {
  AppTextStyles._();

  // --- Auth & Button Styles ---
  static TextStyle get authButton => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 14 * 0.05,
        color: Colors.white,
      );

  // --- Header & Hero Styles ---
  static TextStyle get greeting => GoogleFonts.plusJakartaSans(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: AppColors.textPrimary,
      );

  // --- Section & Common Styles ---
  static TextStyle get sectionTitle => GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      );

  static TextStyle get cardTitle => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      );

  static TextStyle get cardSubtitle => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  static TextStyle get chipText => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get locationText => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  static TextStyle get bottomNavLabel => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w400,
      );
}
