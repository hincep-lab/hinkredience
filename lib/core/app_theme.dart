import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'material.dart';

/// Tmavý prémiový motiv: teplé černohnědé plochy, oranžový akcent.
///
/// Všechny obrazovky berou barvy, tvary a písmo odsud (a z [AppColors],
/// [AppSpace], [AppRadius]) – vzhled se mění na jednom místě.
abstract final class AppTheme {
  static const radius = AppRadius.l;

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.copperGold,
      onPrimary: AppColors.onAccent,
      primaryContainer: AppColors.copper,
      onPrimaryContainer: AppColors.onAccent,
      secondary: AppColors.copper,
      onSecondary: AppColors.onAccent,
      secondaryContainer: AppColors.accentTint,
      onSecondaryContainer: AppColors.copperGold,
      tertiary: AppColors.copperGold,
      onTertiary: AppColors.onAccent,
      error: AppColors.danger,
      onError: Color(0xFF1B0907),
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.background,
      surfaceContainerLow: AppColors.backgroundSecondary,
      surfaceContainer: AppColors.backgroundSecondary,
      surfaceContainerHigh: AppColors.card,
      surfaceContainerHighest: AppColors.cardRaised,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineSoft,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppColors.cardRaised,
      onInverseSurface: AppColors.text,
      inversePrimary: AppColors.copperGold,
    );

    final base = ThemeData(colorScheme: scheme, brightness: Brightness.dark);
    final textTheme = base.textTheme
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
        .copyWith(
          headlineLarge: base.textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            letterSpacing: -0.6,
          ),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.text,
            letterSpacing: -0.5,
            height: 1.15,
          ),
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.text,
            letterSpacing: -0.3,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.text,
            letterSpacing: -0.2,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            color: AppColors.text,
            height: 1.45,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            color: AppColors.text,
            height: 1.4,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          bodySmall: base.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
          labelSmall: base.textTheme.labelSmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        );

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.l),
      borderSide: const BorderSide(color: AppColors.outline),
    );
    final selectedOrange = WidgetStateProperty.resolveWith<Color?>(
      (states) =>
          states.contains(WidgetState.selected) ? AppColors.copper : null,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: AppText.screenTitle,
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: AppColors.outlineSoft),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.outlineSoft,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.card,
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        floatingLabelStyle: const TextStyle(color: AppColors.copperGold),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.copperGold, width: 1.5),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.copper,
          foregroundColor: AppColors.onAccent,
          disabledBackgroundColor: AppColors.cardRaised,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size(64, 52),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.l),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.cardRaised,
          foregroundColor: AppColors.text,
          elevation: 0,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.m),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.text),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.copper
                : AppColors.backgroundSecondary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.onAccent
                : AppColors.text,
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.outline),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.onAccent
              : AppColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.copper
              : AppColors.cardRaised,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(AppColors.outline),
      ),
      radioTheme: RadioThemeData(fillColor: selectedOrange),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.copper,
        thumbColor: AppColors.copperGold,
        inactiveTrackColor: AppColors.cardRaised,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.favorite,
        textColor: AppColors.text,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.cardRaised,
          borderRadius: BorderRadius.circular(AppRadius.s),
          border: Border.all(color: AppColors.outline),
        ),
        textStyle: const TextStyle(color: AppColors.text),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: AppColors.copperGold,
        collapsedIconColor: AppColors.textSecondary,
        shape: Border(),
        collapsedShape: Border(),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: AppColors.backgroundSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.copperGold,
          minimumSize: const Size(64, 52),
          side: const BorderSide(color: AppColors.copper),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.l),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.copperGold),
      ),
      iconTheme: const IconThemeData(color: AppColors.text),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.copper,
        foregroundColor: AppColors.onAccent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.l),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.card,
        selectedColor: AppColors.copper,
        side: const BorderSide(color: AppColors.outline),
        labelStyle: textTheme.labelLarge?.copyWith(color: AppColors.text),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(
          color: AppColors.onAccent,
        ),
        checkmarkColor: AppColors.onAccent,
        // Výběr je poznat podle oranžové; fajfka jen posouvala řádek.
        showCheckmark: false,
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.accentTint,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.m),
        ),
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? AppColors.copperGold
                : AppColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.copperGold
                : AppColors.textSecondary,
          ),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.copperGold,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.copper,
        dividerColor: AppColors.outlineSoft,
        labelStyle: TextStyle(fontWeight: FontWeight.w700),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.cardRaised,
        contentTextStyle: const TextStyle(color: AppColors.text),
        actionTextColor: AppColors.copperGold,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: const BorderSide(color: AppColors.outline),
        ),
        titleTextStyle: AppText.screenTitle,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.outline,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.backgroundSecondary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.outline),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: AppColors.textSecondary, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.copper
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(AppColors.onAccent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.copperGold,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.copperGold,
        textColor: AppColors.text,
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
