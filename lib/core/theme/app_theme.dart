// هو ملف لـ الالوان و الخطوط و هو خاص بـ شكل التطبيق كله
import 'package:flutter/material.dart';

// هو كل مجموعه الوان من 4 درجات، و تغيير شكل التطبيق بيتم من AppTheme.palette بس
class AppPalette {
  const AppPalette({required this.primary, required this.deep, required this.accent, required this.soft});

  final Color primary; // الزراير و الاختيار الحالى
  final Color deep; // خلفيه الهيدر و الميعاد المختار
  final Color accent; // العلامات الصغيره
  final Color soft; // خلفيات التنبيهات الهاديه

  static const roseBlue = AppPalette(
    primary: Color(0xFFD81B66),
    deep: Color(0xFF16266B),
    accent: Color(0xFF4D8DFF),
    soft: Color(0xFFEEF1FF),
  );
}

class AppTheme {
  AppTheme._();

  static const palette = AppPalette.roseBlue;
  static const ink = Color(0xFF1B1D28);
  static const star = Color(0xFFF5A524);

  static ThemeData light(String lang) => _build(Brightness.light, lang);
  static ThemeData dark(String lang) => _build(Brightness.dark, lang);

  static ColorScheme _scheme(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: palette.deep, brightness: brightness);
    if (brightness == Brightness.light) {
      return base.copyWith(
        primary: palette.primary,
        onPrimary: Colors.white,
        primaryContainer: palette.soft,
        onPrimaryContainer: palette.deep,
        secondary: palette.deep,
        onSecondary: Colors.white,
        tertiary: palette.accent,
        onTertiary: ink,
        surface: Colors.white,
        onSurface: ink,
        onSurfaceVariant: const Color(0xFF5D6475),
        surfaceContainerLow: const Color(0xFFF7F8FA),
        surfaceContainer: const Color(0xFFF2F4F7),
        surfaceContainerHighest: const Color(0xFFEAECF0),
        outline: const Color(0xFF8A91A0),
        outlineVariant: const Color(0xFFE4E7EC),
        surfaceTint: Colors.transparent,
      );
    }
    // فى الوضع الغامق بنفتح درجات الالوان عشان الكلام يفضل واضح على الخلفيه السودا
    return base.copyWith(
      primary: Color.lerp(palette.primary, Colors.white, .35),
      onPrimary: const Color(0xFF14151D),
      primaryContainer: Color.lerp(palette.deep, const Color(0xFF14151D), .35),
      onPrimaryContainer: Colors.white,
      secondary: Color.lerp(palette.deep, Colors.white, .8),
      onSecondary: ink,
      tertiary: palette.accent,
      onTertiary: ink,
      surface: const Color(0xFF14151D),
      onSurface: const Color(0xFFF2F3F7),
      onSurfaceVariant: const Color(0xFFABB1C0),
      surfaceContainerLow: const Color(0xFF1B1D27),
      surfaceContainer: const Color(0xFF20222E),
      surfaceContainerHighest: const Color(0xFF0C0D12),
      outline: const Color(0xFF7C8394),
      outlineVariant: const Color(0xFF2E3140),
      surfaceTint: Colors.transparent,
    );
  }

  static ThemeData _build(Brightness brightness, String lang) {
    final scheme = _scheme(brightness);
    final isAr = lang == 'ar';
    // Inter لـ الانجليزى و IBM Plex Sans Arabic لـ العربى، و كل واحد فيهم بديل للتانى لو النص مختلط
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: isAr ? 'PlexArabic' : 'Inter',
      fontFamilyFallback: [isAr ? 'Inter' : 'PlexArabic'],
    );
    // المسافات بين الحروف بتكسر اتصال الحروف العربى، فبنستخدمها فى الانجليزى بس
    TextStyle? s(TextStyle? t, double size, FontWeight w, {double spacing = 0, double? height}) => t?.copyWith(
        fontSize: size, fontWeight: w, letterSpacing: isAr ? 0 : spacing, height: height, color: scheme.onSurface);
    final t = base.textTheme;
    final text = t.copyWith(
      headlineMedium: s(t.headlineMedium, 28, isAr ? FontWeight.w700 : FontWeight.w800, spacing: -.6, height: isAr ? 1.4 : 1.2),
      titleLarge: s(t.titleLarge, 22, isAr ? FontWeight.w700 : FontWeight.w800, spacing: -.4, height: 1.3),
      titleMedium: s(t.titleMedium, 17, FontWeight.w700, spacing: -.2, height: 1.35),
      titleSmall: s(t.titleSmall, 15, FontWeight.w600, height: 1.35),
      bodyLarge: s(t.bodyLarge, 16, FontWeight.w400, height: 1.45),
      bodyMedium: s(t.bodyMedium, 14, FontWeight.w400, height: 1.45),
      bodySmall: s(t.bodySmall, 13, FontWeight.w400, height: 1.4),
      labelLarge: s(t.labelLarge, 15, FontWeight.w600),
    );
    final radius = BorderRadius.circular(14);
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        focusedBorder: border(scheme.primary, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge?.copyWith(fontSize: 14),
          side: BorderSide(color: scheme.outlineVariant),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.secondary,
          selectedForegroundColor: scheme.onSecondary,
          foregroundColor: scheme.onSurfaceVariant,
          side: BorderSide(color: scheme.outlineVariant),
          minimumSize: const Size(48, 44),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((st) =>
            IconThemeData(size: 25, color: st.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)),
        labelTextStyle: WidgetStateProperty.resolveWith((st) => text.bodySmall!.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: st.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: UnderlineTabIndicator(borderSide: BorderSide(color: scheme.primary, width: 3)),
        dividerColor: scheme.outlineVariant,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    );
  }
}

/// ألوان ثابتة لحالات الحجز (بنستخدمها في كذا شاشة)
class StatusColors {
  StatusColors._();
  static const confirmed = Color(0xFF1B7F4B);
  static const pending = Color(0xFFA85B00);
  static const cancelled = Color(0xFF667085);
  static const completed = Color(0xFF1F5FBF);
  static const noShow = Color(0xFFC0262D);
}
