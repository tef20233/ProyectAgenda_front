import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color brandPrimary = Color(0xFF7C3AED);
  static const Color brandPrimaryDark = Color(0xFFF8F4FF);
  static const Color brandGradientEnd = Color(0xFFC89CFF);
  static const Color brandLavender = Color(0xFFB88BFF);
  static const Color background = Color(0x730B0812); // ~45% opacity
  static const Color surface = Color(0x8C14111D); // ~55% opacity
  static const Color surfaceRaised = Color(0x991B1628); // ~60% opacity
  static const Color surfaceMuted = Color(0x66110D18); // ~40% opacity
  static const Color surfaceInteractive = Color(0xFF241B38);
  static const Color divider = Color(0xFF312645);
  static const Color textPrimary = Color(0xFFF7F3FF);
  static const Color textSecondary = Color(0xFFA49BB8);
  static const Color success = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFFFA24C);
  static const Color error = Color(0xFFFF6B9A);
  static const Color info = Color(0xFF8AA0FF);
  static const Color accentTeal = Color(0xFF67E8F9);
  static const Color accentSky = Color(0xFF7DD3FC);
  static const Color accentViolet = Color(0xFFB59BFF);
  static const Color accentPink = Color(0xFFD9A8F6);
  static const Color accentIndigo = Color(0xFF2A2145);
  static const Color accentDeepViolet = Color(0xFF5A2AA4);
  static const Color accentOrange = Color(0xFFFFA24C);
  static const Color backdropTop = Color(0x73130C21); // ~45%
  static const Color backdropBottom = Color(0x734A1694); // ~45%
  static const Color heroGradientStart = Color(0xFF2A1644);
  static const Color heroGradientMiddle = Color(0xFF6E35E6);
  static const Color heroGradientEnd = Color(0xFFA779FF);
  static const Color imagePlaceholderStart = Color(0xFF24153F);
  static const Color imagePlaceholderEnd = Color(0xFF120A22);
  static const Color glowPrimary = Color(0x337C3AED);
  static const Color glowSecondary = Color(0x22C89CFF);

  static const LinearGradient screenBackdropGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [backdropTop, background, backdropBottom],
  );

  static const LinearGradient heroPanelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroGradientStart, heroGradientMiddle, heroGradientEnd],
  );

  static const LinearGradient imagePlaceholderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [imagePlaceholderStart, imagePlaceholderEnd],
  );

  static ThemeData get light {
    final scheme =
        const ColorScheme.dark(
          primary: brandPrimary,
          onPrimary: brandPrimaryDark,
          secondary: brandGradientEnd,
          onSecondary: brandPrimaryDark,
          surface: surface,
          onSurface: textPrimary,
          error: error,
          onError: Colors.white,
        ).copyWith(
          tertiary: accentSky,
          onTertiary: brandPrimaryDark,
          surfaceContainerLowest: background,
          surfaceContainerLow: surfaceMuted,
          surfaceContainer: surface,
          surfaceContainerHigh: surfaceRaised,
          surfaceContainerHighest: surfaceInteractive,
          outline: divider,
          outlineVariant: const Color(0xFF393939),
          inverseSurface: const Color(0xFFF3F4F6),
          onInverseSurface: const Color(0xFF1C1230),
          inversePrimary: brandPrimary,
          shadow: Colors.black,
          scrim: Colors.black,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      splashFactory: InkRipple.splashFactory,
    );

    final textTheme = TextTheme(
      displayLarge: GoogleFonts.poppins(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      displayMedium: GoogleFonts.poppins(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      headlineLarge: GoogleFonts.poppins(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      headlineMedium: GoogleFonts.poppins(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      headlineSmall: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      titleLarge: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      ),
      titleMedium: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: textPrimary,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textSecondary,
      ),
      labelLarge: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: brandPrimaryDark,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: divider),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shadowColor: const Color(0x66000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: divider),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: brandPrimary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: error, width: 1.6),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: textSecondary),
        labelStyle: textTheme.bodyMedium?.copyWith(color: textSecondary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: brandPrimaryDark,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: textTheme.labelLarge,
          elevation: 0,
          shadowColor: brandPrimary.withValues(alpha: 0.18),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: divider),
          foregroundColor: textPrimary,
          backgroundColor: surface,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandPrimary,
          textStyle: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brandPrimary,
        foregroundColor: brandPrimaryDark,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surfaceRaised,
        selectedColor: brandLavender,
        disabledColor: surfaceRaised,
        side: const BorderSide(color: divider),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: textSecondary,
        ),
        secondaryLabelStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: brandPrimary,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return const Color(0xFF6B7280);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary.withValues(alpha: 0.34);
          }
          return const Color(0xFF3A3A3A);
        }),
        trackOutlineColor: WidgetStatePropertyAll(
          divider.withValues(alpha: 0.9),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: divider,
        indicator: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            colors: [brandPrimary, brandGradientEnd],
          ),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: brandPrimaryDark,
        unselectedLabelColor: textSecondary,
        labelStyle: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
        tileColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: surfaceRaised,
        collapsedBackgroundColor: surfaceRaised,
        iconColor: brandPrimary,
        collapsedIconColor: textSecondary,
        textColor: textPrimary,
        collapsedTextColor: textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: divider),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: divider),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: divider),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(brandPrimaryDark),
        side: const BorderSide(color: divider, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return textSecondary;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: brandPrimary,
        linearTrackColor: divider,
        circularTrackColor: divider,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surfaceRaised,
        surfaceTintColor: Colors.transparent,
        dividerColor: divider,
        headerBackgroundColor: background,
        headerForegroundColor: textPrimary,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimaryDark;
          }
          if (states.contains(WidgetState.disabled)) {
            return textSecondary.withValues(alpha: 0.45);
          }
          return textPrimary;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return null;
        }),
        todayForegroundColor: const WidgetStatePropertyAll(brandPrimary),
        todayBorder: const BorderSide(color: brandPrimary, width: 1.4),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimaryDark;
          }
          return textPrimary;
        }),
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return null;
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: divider),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: surfaceRaised,
        dialBackgroundColor: surfaceInteractive,
        dialHandColor: brandPrimary,
        hourMinuteColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return surfaceInteractive;
        }),
        hourMinuteTextColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimaryDark;
          }
          return textPrimary;
        }),
        dayPeriodColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimary;
          }
          return surfaceInteractive;
        }),
        dayPeriodTextColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return brandPrimaryDark;
          }
          return textPrimary;
        }),
        dialTextColor: textPrimary,
        entryModeIconColor: brandPrimary,
        helpTextStyle: textTheme.bodyMedium?.copyWith(
          color: textSecondary,
          fontWeight: FontWeight.w600,
        ),
        hourMinuteTextStyle: textTheme.headlineLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: divider),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: brandPrimary,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? brandPrimaryDark : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? brandPrimaryDark : textSecondary,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceRaised,
        contentTextStyle: GoogleFonts.inter(
          color: textPrimary,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actionTextColor: brandPrimary,
        elevation: 0,
      ),
      dividerTheme: const DividerThemeData(
        color: divider,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
