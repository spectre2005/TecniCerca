import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Colores semánticos de TecniCerca para claro y oscuro.
///
/// Las pantallas leen estos valores con `context.colors` en lugar de usar
/// hexadecimales sueltos, así ambos temas se mantienen coherentes.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.accentInk,
    required this.brass,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.neutralSoft,
    required this.ticket,
    required this.ticketInk,
    required this.ticketMuted,
    required this.ticketLine,
    required this.ticketAccent,
    required this.shadow,
  });

  final Color background, surface, surfaceHigh, ink, muted, line;
  final Color accent, accentSoft, onAccent, accentInk, brass;
  final Color warning, warningSoft, danger, dangerSoft, neutralSoft;
  final Color ticket, ticketInk, ticketMuted, ticketLine, ticketAccent;
  final List<BoxShadow> shadow;

  static const light = AppColors(
    background: Color(0xFFF4F6F5),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE9EDEB),
    ink: Color(0xFF101B24),
    muted: Color(0xFF5B6770),
    line: Color(0xFFE3E8E6),
    accent: Color(0xFF0B7A68),
    accentSoft: Color(0xFFE2F1EC),
    onAccent: Color(0xFFFFFFFF),
    accentInk: Color(0xFF08594C),
    brass: Color(0xFF9A6B1F),
    warning: Color(0xFF8A4F00),
    warningSoft: Color(0xFFFBF0DC),
    danger: Color(0xFFB4232C),
    dangerSoft: Color(0xFFFBE6E7),
    neutralSoft: Color(0xFFE8ECEE),
    ticket: Color(0xFF101B24),
    ticketInk: Color(0xFFECF1EF),
    ticketMuted: Color(0xFF9AA7AE),
    ticketLine: Color(0xFF33404A),
    ticketAccent: Color(0xFF4CC9AE),
    shadow: [
      BoxShadow(color: Color(0x0F101B24), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(
        color: Color(0x14101B24),
        blurRadius: 28,
        offset: Offset(0, 10),
      ),
    ],
  );

  static const dark = AppColors(
    background: Color(0xFF0D1216),
    surface: Color(0xFF161D22),
    surfaceHigh: Color(0xFF1E272D),
    ink: Color(0xFFECF1EF),
    muted: Color(0xFF9AA7AE),
    line: Color(0xFF263037),
    accent: Color(0xFF4CC9AE),
    accentSoft: Color(0xFF15302B),
    onAccent: Color(0xFF0D1216),
    accentInk: Color(0xFF7FDCC6),
    brass: Color(0xFFD9AE5F),
    warning: Color(0xFFF0C171),
    warningSoft: Color(0xFF2E2614),
    danger: Color(0xFFFF8A8F),
    dangerSoft: Color(0xFF34191C),
    neutralSoft: Color(0xFF232C32),
    ticket: Color(0xFF1E272D),
    ticketInk: Color(0xFFECF1EF),
    ticketMuted: Color(0xFF9AA7AE),
    ticketLine: Color(0xFF33404A),
    ticketAccent: Color(0xFF4CC9AE),
    shadow: [],
  );

  bool get isDark => background.computeLuminance() < .2;

  /// Fondo y trazo de un icono de categoría, ajustados a cada tema para
  /// conservar el matiz del servicio con contraste suficiente.
  ({Color fondo, Color trazo}) tono(Color base) {
    final hsl = HSLColor.fromColor(base);
    if (isDark) {
      return (
        fondo: Color.alphaBlend(base.withValues(alpha: .16), surface),
        trazo: hsl
            .withLightness(.74)
            .withSaturation((hsl.saturation * .8).clamp(0, 1))
            .toColor(),
      );
    }
    return (
      fondo: Color.alphaBlend(base.withValues(alpha: .10), surface),
      trazo: hsl.withLightness((hsl.lightness * .72).clamp(.22, .38)).toColor(),
    );
  }

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceHigh: c(surfaceHigh, other.surfaceHigh),
      ink: c(ink, other.ink),
      muted: c(muted, other.muted),
      line: c(line, other.line),
      accent: c(accent, other.accent),
      accentSoft: c(accentSoft, other.accentSoft),
      onAccent: c(onAccent, other.onAccent),
      accentInk: c(accentInk, other.accentInk),
      brass: c(brass, other.brass),
      warning: c(warning, other.warning),
      warningSoft: c(warningSoft, other.warningSoft),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      neutralSoft: c(neutralSoft, other.neutralSoft),
      ticket: c(ticket, other.ticket),
      ticketInk: c(ticketInk, other.ticketInk),
      ticketMuted: c(ticketMuted, other.ticketMuted),
      ticketLine: c(ticketLine, other.ticketLine),
      ticketAccent: c(ticketAccent, other.ticketAccent),
      shadow: t < .5 ? shadow : other.shadow,
    );
  }
}

extension AppThemeContext on BuildContext {
  /// Colores del tema activo; si una pantalla se monta sin [AppTheme]
  /// (por ejemplo en pruebas), se usa la variante según el brillo.
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);

  TextTheme get text => Theme.of(this).textTheme;

  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}

/// Duraciones y curvas compartidas por todas las animaciones.
abstract final class Motion {
  static const press = Duration(milliseconds: 120);
  static const state = Duration(milliseconds: 240);
  static const page = Duration(milliseconds: 340);
  static const stagger = Duration(milliseconds: 30);
  static const curve = Curves.easeOutCubic;
  static const emphasized = Curves.easeOutQuint;
}

/// Radios por jerarquía: cuanto más importante la superficie, más suave.
abstract final class Radii {
  static const sheet = 28.0;
  static const card = 20.0;
  static const control = 14.0;
  static const chip = 999.0;
}

abstract final class AppTheme {
  // Se conservan por compatibilidad con código y pruebas existentes.
  static const navy = Color(0xFF101B24);
  static const teal = Color(0xFF0B7A68);
  static const mint = Color(0xFF4CC9AE);
  static const background = Color(0xFFF4F6F5);
  static const muted = Color(0xFF5B6770);

  static const fontFamily = 'Onest';

  static ThemeData get light => _build(AppColors.light, Brightness.light);
  static ThemeData get dark => _build(AppColors.dark, Brightness.dark);

  static TextTheme _textTheme(AppColors c) {
    TextStyle s(double size, FontWeight w, {double h = 1.3, double ls = 0}) =>
        TextStyle(
          fontFamily: fontFamily,
          fontSize: size,
          fontWeight: w,
          height: h,
          letterSpacing: ls,
          color: c.ink,
        );
    return TextTheme(
      displaySmall: s(34, FontWeight.w700, h: 1.1, ls: -0.8),
      headlineLarge: s(30, FontWeight.w700, h: 1.15, ls: -0.7),
      headlineMedium: s(26, FontWeight.w700, h: 1.15, ls: -0.5),
      headlineSmall: s(22, FontWeight.w600, h: 1.2, ls: -0.3),
      titleLarge: s(20, FontWeight.w600, h: 1.25, ls: -0.2),
      titleMedium: s(17, FontWeight.w600, h: 1.3),
      titleSmall: s(15, FontWeight.w600, h: 1.3),
      bodyLarge: s(16, FontWeight.w400, h: 1.5),
      bodyMedium: s(15, FontWeight.w400, h: 1.45),
      bodySmall: s(13, FontWeight.w400, h: 1.4).copyWith(color: c.muted),
      labelLarge: s(16, FontWeight.w600, h: 1.2),
      labelMedium: s(13, FontWeight.w500, h: 1.2),
      labelSmall: s(12, FontWeight.w500, h: 1.2),
    );
  }

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      primaryContainer: c.accentSoft,
      onPrimaryContainer: c.accentInk,
      secondary: c.accent,
      onSecondary: c.onAccent,
      secondaryContainer: c.accentSoft,
      onSecondaryContainer: c.accentInk,
      tertiary: c.brass,
      onTertiary: c.surface,
      error: c.danger,
      onError: c.surface,
      errorContainer: c.dangerSoft,
      onErrorContainer: c.danger,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surfaceHigh,
      surfaceContainerHighest: c.surfaceHigh,
      outline: c.line,
      outlineVariant: c.line,
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface: c.ink,
      onInverseSurface: c.surface,
      inversePrimary: c.accentSoft,
    );
    final text = _textTheme(c);
    final control = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.control),
    );
    const buttonSize = Size(64, 52);
    final buttonText = text.labelLarge!.copyWith(color: null);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      dividerColor: c.line,
      splashFactory: InkSparkle.splashFactory,
      extensions: [c],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: c.ink),
        actionsIconTheme: IconThemeData(color: c.ink),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: BorderSide(color: c.line),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.muted,
        textColor: c.ink,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.ink,
        secondarySelectedColor: c.ink,
        checkmarkColor: c.surface,
        side: BorderSide(color: c.line),
        labelStyle: text.labelMedium!.copyWith(fontSize: 14, color: c.ink),
        secondaryLabelStyle: text.labelMedium!.copyWith(
          fontSize: 14,
          color: c.surface,
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        showCheckmark: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.surfaceHigh,
          disabledForegroundColor: c.muted,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: control,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.accentSoft,
          foregroundColor: c.accentInk,
          minimumSize: buttonSize,
          shape: control,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: BorderSide(color: c.line),
          backgroundColor: c.surface,
          shape: control,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          minimumSize: const Size(48, 44),
          shape: control,
          textStyle: text.labelLarge!.copyWith(fontSize: 15, color: null),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.surface,
          selectedBackgroundColor: c.ink,
          selectedForegroundColor: c.surface,
          foregroundColor: c.ink,
          side: BorderSide(color: c.line),
          textStyle: text.labelMedium!.copyWith(fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: c.muted),
        floatingLabelStyle: TextStyle(color: c.accent),
        hintStyle: TextStyle(color: c.muted),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
        helperStyle: text.bodySmall,
        border: border(c.line),
        enabledBorder: border(c.line),
        disabledBorder: border(c.line.withValues(alpha: .5)),
        focusedBorder: border(c.accent, 1.6),
        errorBorder: border(c.danger),
        focusedErrorBorder: border(c.danger, 1.6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.accentSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall!.copyWith(
            color: states.contains(WidgetState.selected) ? c.ink : c.muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? c.accentInk
                : c.muted,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.ink,
        unselectedLabelColor: c.muted,
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall!.copyWith(
          fontWeight: FontWeight.w500,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(11),
          boxShadow: c.shadow.isEmpty
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x14101B24),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(Radii.sheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sheet),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium!.copyWith(color: c.muted),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.isDark ? c.surfaceHigh : c.ink,
        contentTextStyle: text.bodyMedium!.copyWith(
          color: c.isDark ? c.ink : c.surface,
        ),
        actionTextColor: c.ticketAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        elevation: 0,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: c.muted, width: 1.5),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbColor: const WidgetStatePropertyAll(Color(0xFFFFFFFF)),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.surfaceHigh,
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.accent,
        textColor: c.onAccent,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.line,
        circularTrackColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
      ),
      cupertinoOverrideTheme: CupertinoThemeData(primaryColor: c.accent),
    );
  }
}
