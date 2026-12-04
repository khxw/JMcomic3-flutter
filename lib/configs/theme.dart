import 'package:event/event.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import '../basic/commons.dart';
import '../basic/log.dart';
import '../basic/methods.dart';
import '../basic/reader_system_ui.dart';
import '../screens/components/glass_ui.dart';
import 'string_property.dart';

const _seedColor = Color(0xFFECEFF2);

final ColorScheme _lightColorScheme = ColorScheme.fromSeed(
  seedColor: _seedColor,
  brightness: Brightness.light,
);

final ColorScheme _darkColorScheme = ColorScheme.fromSeed(
  seedColor: _seedColor,
  brightness: Brightness.dark,
);

final Map<String, ThemeData> _themeCache = {};

ThemeData _themeFor(Brightness brightness) {
  final glass = normalizeGlassThemeCode(glassTheme);
  final cacheKey = '${brightness.name}:$glass';
  return _themeCache.putIfAbsent(cacheKey, () {
    final scheme =
        brightness == Brightness.light ? _lightColorScheme : _darkColorScheme;
    final glassTheme = _buildGlassTheme(glass, scheme, brightness);
    return _buildAppTheme(scheme, brightness, glassTheme);
  });
}

ThemeData get lightTheme =>
    theme != "2" ? _themeFor(Brightness.light) : _themeFor(Brightness.dark);

ThemeData get darkTheme =>
    theme != "1" ? _themeFor(Brightness.dark) : _themeFor(Brightness.light);

const _propertyName = "theme";
late String theme = "0";
const _glassPropertyName = "glass_theme";
late String glassTheme = "0";

/// 归一化本地持久化的主题配置。
///
/// 旧缓存和手工脚本可能保存 `auto/light/dark`、大小写混合文本或 JSON 字符串包装；
/// 初始化时统一收敛到现有协议的 `0/1/2`，避免设置页显示 `-` 或状态栏颜色误判。
String normalizeThemeCode(String raw) {
  final value = parseStringPropertyValue(raw, trim: true).toLowerCase();
  switch (value) {
    case "0":
    case "auto":
    case "system":
      return "0";
    case "1":
    case "light":
      return "1";
    case "2":
    case "dark":
      return "2";
    default:
      return "0";
  }
}

String normalizeGlassThemeCode(String raw) {
  final value = parseStringPropertyValue(raw, trim: true).toLowerCase();
  switch (value) {
    case "0":
    case "standard":
    case "off":
      return "0";
    case "1":
    case "frost":
    case "frosted":
      return "1";
    case "2":
    case "ink":
    case "smoked":
      return "2";
    case "3":
    case "sea":
    case "sea-salt":
      return "3";
    case "4":
    case "midnight":
      return "4";
    default:
      return "0";
  }
}

Map<String, String> _nameMap(BuildContext context) {
  return {
    "0": context.l10n.tr("自动 (如果设备支持)", en: "Auto (if supported)"),
    "1": context.l10n.tr("保持亮色", en: "Always light"),
    "2": context.l10n.tr("保持暗色", en: "Always dark"),
  };
}

Map<String, String> _glassNameMap(BuildContext context) {
  return {
    "0": context.l10n.tr("标准（关闭模糊）", en: "Standard (blur off)"),
    "1": context.l10n.tr("柔雾玻璃", en: "Soft Frost"),
    "2": context.l10n.tr("墨晶玻璃", en: "Ink Glass"),
    "3": context.l10n.tr("海盐玻璃", en: "Sea Salt Glass"),
    "4": context.l10n.tr("午夜玻璃", en: "Midnight Glass"),
  };
}

AppGlassTheme _buildGlassTheme(
  String code,
  ColorScheme scheme,
  Brightness brightness,
) {
  final dark = brightness == Brightness.dark;
  switch (code) {
    case "1":
      return AppGlassTheme(
        code: code,
        enabled: true,
        blurSigma: dark ? 13 : 16,
        baseColor: dark ? const Color(0xFF0C1218) : const Color(0xFFEDF3F7),
        surfaceColor: dark
            ? Colors.black.withValues(alpha: .36)
            : Colors.white.withValues(alpha: .58),
        chromeColor: dark
            ? Colors.black.withValues(alpha: .32)
            : Colors.white.withValues(alpha: .64),
        borderColor: dark
            ? Colors.white.withValues(alpha: .15)
            : Colors.white.withValues(alpha: .76),
        shadowColor: Colors.black.withValues(alpha: dark ? .20 : .08),
        glowPrimary: const Color(0x6686C8FF),
        glowSecondary: const Color(0x55C9B8FF),
        backdropColors: dark
            ? const [
                Color(0xFF0B1117),
                Color(0xFF17232D),
                Color(0xFF22202E),
              ]
            : const [
                Color(0xFFF7FAFC),
                Color(0xFFE2ECF3),
                Color(0xFFE8E6F7),
              ],
      );
    case "2":
      // This follows the reader info bar: 8px blur, 28% black and a 16%
      // white hairline while retaining brightness-appropriate text contrast.
      return AppGlassTheme(
        code: code,
        enabled: true,
        blurSigma: 8,
        baseColor: dark ? const Color(0xFF0A0C0F) : const Color(0xFFE9EAEC),
        surfaceColor: dark
            ? Colors.black.withValues(alpha: .28)
            : Colors.white.withValues(alpha: .52),
        chromeColor: dark
            ? Colors.black.withValues(alpha: .28)
            : Colors.white.withValues(alpha: .56),
        borderColor: dark
            ? Colors.white.withValues(alpha: .16)
            : Colors.black.withValues(alpha: .09),
        shadowColor: Colors.black.withValues(alpha: dark ? .24 : .07),
        glowPrimary: const Color(0x443D8EA3),
        glowSecondary: const Color(0x33D4B483),
        backdropColors: dark
            ? const [
                Color(0xFF080A0D),
                Color(0xFF1C1D21),
                Color(0xFF242023),
              ]
            : const [
                Color(0xFFF1F1F2),
                Color(0xFFD9DADD),
                Color(0xFFEEE4E1),
              ],
      );
    case "3":
      return AppGlassTheme(
        code: code,
        enabled: true,
        blurSigma: 18,
        baseColor: dark ? const Color(0xFF06151A) : const Color(0xFFE8F4F5),
        surfaceColor: dark
            ? const Color(0x8A071B20)
            : Colors.white.withValues(alpha: .55),
        chromeColor: dark
            ? const Color(0x990A252C)
            : Colors.white.withValues(alpha: .60),
        borderColor: dark ? const Color(0x6A72D4DE) : const Color(0x6688C8D0),
        shadowColor: const Color(0x3300444D),
        glowPrimary: const Color(0x664DC9D6),
        glowSecondary: const Color(0x554D8FE8),
        backdropColors: dark
            ? const [
                Color(0xFF06161A),
                Color(0xFF0E2A31),
                Color(0xFF10232E),
              ]
            : const [
                Color(0xFFEFFBFB),
                Color(0xFFCDE9EC),
                Color(0xFFDCEAF8),
              ],
      );
    case "4":
      return AppGlassTheme(
        code: code,
        enabled: true,
        blurSigma: 20,
        baseColor: dark ? const Color(0xFF080B16) : const Color(0xFFEEF0F8),
        surfaceColor: dark
            ? const Color(0x990B1220)
            : Colors.white.withValues(alpha: .52),
        chromeColor: dark
            ? const Color(0xA60D1526)
            : Colors.white.withValues(alpha: .58),
        borderColor: dark ? const Color(0x557AA2FF) : const Color(0x445C6F9E),
        shadowColor: const Color(0x44030612),
        glowPrimary: const Color(0x667A8DFF),
        glowSecondary: const Color(0x55B66DFF),
        backdropColors: dark
            ? const [
                Color(0xFF070A14),
                Color(0xFF10172B),
                Color(0xFF20172F),
              ]
            : const [
                Color(0xFFF5F6FD),
                Color(0xFFDEE3F6),
                Color(0xFFEDE3F7),
              ],
      );
    default:
      return AppGlassTheme(
        code: "0",
        enabled: false,
        blurSigma: 0,
        baseColor: scheme.background,
        surfaceColor: scheme.surfaceContainerLow,
        chromeColor: scheme.surface,
        borderColor: scheme.outlineVariant.withValues(alpha: .55),
        shadowColor: Colors.black.withValues(alpha: dark ? .16 : .055),
        glowPrimary: Colors.transparent,
        glowSecondary: Colors.transparent,
        backdropColors: [
          scheme.background,
          scheme.background,
          scheme.background,
        ],
      );
  }
}

ThemeData _buildAppTheme(
  ColorScheme scheme,
  Brightness brightness,
  AppGlassTheme glass,
) {
  final typography = Typography.material2021();
  final baseTextTheme =
      brightness == Brightness.light ? typography.black : typography.white;
  final textTheme = _buildTextTheme(baseTextTheme, scheme);
  final overlayStyle = brightness == Brightness.dark
      ? const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemStatusBarContrastEnforced: false,
        )
      : const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemStatusBarContrastEnforced: false,
        );
  final navLabelStyle = (textTheme.labelMedium ??
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w400))
      .copyWith(fontSize: 11, fontWeight: FontWeight.w400);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [glass],
    typography: typography,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor:
        glass.enabled ? Colors.transparent : scheme.background,
    dialogBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: glass.enabled ? Colors.transparent : scheme.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      systemOverlayStyle: overlayStyle,
      toolbarHeight: 48,
      centerTitle: false,
      titleTextStyle: textTheme.titleMedium,
    ),
    bottomAppBarTheme: BottomAppBarThemeData(
      color: glass.enabled ? Colors.transparent : scheme.surface,
      elevation: 1,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: glass.enabled ? Colors.transparent : scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      elevation: 2,
      height: 56,
      labelTextStyle: MaterialStatePropertyAll(navLabelStyle),
      iconTheme: MaterialStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 22,
          color: states.contains(MaterialState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.onSurface,
      unselectedLabelColor: scheme.onSurfaceVariant,
      labelStyle: textTheme.titleSmall,
      unselectedLabelStyle: textTheme.titleSmall,
    ),
    splashFactory: InkRipple.splashFactory,
    splashColor: scheme.primary.withOpacity(.12),
    highlightColor: scheme.primary.withOpacity(.06),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 4,
    ),
    cardTheme: CardThemeData(
      color: glass.enabled ? glass.surfaceColor : null,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: glass.enabled
          ? scheme.surfaceContainerLow.withValues(alpha: .94)
          : scheme.surfaceContainerLow,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: .22),
      surfaceTintColor: Colors.transparent,
      iconColor: scheme.primary,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: .58),
        ),
      ),
      titleTextStyle:
          textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      contentTextStyle: textTheme.bodyMedium?.copyWith(height: 1.5),
      actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: glass.enabled
          ? scheme.surface.withValues(alpha: .94)
          : scheme.surface,
      modalBackgroundColor: glass.enabled
          ? scheme.surface.withValues(alpha: .94)
          : scheme.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: .24),
      modalElevation: 12,
      showDragHandle: false,
      dragHandleColor: scheme.onSurface.withValues(alpha: .22),
      dragHandleSize: const Size(38, 4),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: glass.enabled
          ? scheme.surfaceVariant.withValues(alpha: .94)
          : scheme.surfaceVariant,
      contentTextStyle: textTheme.bodyMedium
          ?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w400),
      behavior: SnackBarBehavior.floating,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: glass.enabled
          ? scheme.surfaceVariant.withValues(alpha: .68)
          : scheme.surfaceVariant,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary),
      ),
      labelStyle:
          textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(scheme.secondary),
        foregroundColor: MaterialStatePropertyAll(scheme.onSecondary),
        shape: MaterialStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        textStyle: MaterialStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: MaterialStatePropertyAll(scheme.primary),
        foregroundColor: MaterialStatePropertyAll(scheme.onPrimary),
        shape: MaterialStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        textStyle: MaterialStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: MaterialStatePropertyAll(scheme.primary),
        shape: MaterialStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        overlayColor: MaterialStatePropertyAll(scheme.primary.withOpacity(.12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: MaterialStatePropertyAll(scheme.primary),
        textStyle: MaterialStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceVariant,
      selectedColor: scheme.secondaryContainer,
      secondarySelectedColor: scheme.primaryContainer,
      labelStyle: textTheme.bodyMedium,
      secondaryLabelStyle: textTheme.bodyMedium,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.onSurface.withOpacity(.2),
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withOpacity(.16),
      trackHeight: 3,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: MaterialStatePropertyAll(scheme.primary),
      trackColor: MaterialStatePropertyAll(scheme.primary.withOpacity(.5)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: MaterialStatePropertyAll(scheme.primary),
      checkColor: MaterialStatePropertyAll(scheme.onPrimary),
    ),
    radioTheme: RadioThemeData(
      fillColor: MaterialStatePropertyAll(scheme.primary),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 0.8,
    ),
  );
}

TextTheme _buildTextTheme(TextTheme base, ColorScheme scheme) {
  return base.copyWith(
    titleLarge: (base.titleLarge ?? const TextStyle()).copyWith(
      fontSize: 19,
      fontWeight: FontWeight.w500,
      height: 1.2,
      color: scheme.onSurface,
    ),
    titleMedium: (base.titleMedium ?? const TextStyle()).copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.25,
      color: scheme.onSurface,
    ),
    titleSmall: (base.titleSmall ?? const TextStyle()).copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.3,
      color: scheme.onSurface,
    ),
    bodyLarge: (base.bodyLarge ?? const TextStyle()).copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: scheme.onSurface,
    ),
    bodyMedium: (base.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: scheme.onSurface,
    ),
    bodySmall: (base.bodySmall ?? const TextStyle()).copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: (base.labelLarge ?? const TextStyle()).copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.2,
      color: scheme.onSurface,
    ),
    labelMedium: (base.labelMedium ?? const TextStyle()).copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    ),
    labelSmall: (base.labelSmall ?? const TextStyle()).copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      height: 1.2,
      color: scheme.onSurfaceVariant,
    ),
  );
}

Future initTheme() async {
  try {
    // System UI is an optional platform capability. A desktop/web embedder
    // may not implement the channel; initialization must still continue with
    // the selected theme instead of redirecting the whole app to an error
    // screen.
    await setTrackedSystemUiMode(
      SystemUiMode.edgeToEdge,
      overlays: SystemUiOverlay.values,
    );
  } catch (error, stackTrace) {
    debugPrient(
      'system-ui initialization unavailable: '
      '${error.runtimeType}/${stackTrace.runtimeType}',
    );
  }
  theme = normalizeThemeCode(await methods.loadProperty(_propertyName));
  glassTheme = normalizeGlassThemeCode(
    await methods.loadProperty(_glassPropertyName),
  );
  themeEvent.broadcast();
  _reloadBarColor();
}

String themeName(BuildContext context) {
  return _nameMap(context)[theme] ?? "-";
}

Future chooseTheme(BuildContext context) async {
  final nameMap = _nameMap(context);
  String? choose = await chooseMapDialog(context,
      title: context.l10n.tr("选择主题", en: "Choose theme"),
      values: nameMap.map((key, value) => MapEntry(value, key)));
  if (choose != null) {
    await methods.saveProperty(_propertyName, choose);
    theme = choose;
    themeEvent.broadcast();
    _reloadBarColor();
  }
}

String glassThemeName(BuildContext context) {
  return _glassNameMap(context)[glassTheme] ?? "-";
}

Future chooseGlassTheme(BuildContext context) async {
  final nameMap = _glassNameMap(context);
  String? choose = await chooseMapDialog(
    context,
    title: context.l10n.tr("选择玻璃主题", en: "Choose glass theme"),
    values: nameMap.map((key, value) => MapEntry(value, key)),
    tips: context.l10n.tr(
      "以阅读信息条的模糊材质为基准，可随时切回标准界面。",
      en: "Based on the reader info bar material. You can return to the standard UI at any time.",
    ),
  );
  if (choose == null) return;
  choose = normalizeGlassThemeCode(choose);
  await methods.saveProperty(_glassPropertyName, choose);
  glassTheme = choose;
  themeEvent.broadcast();
  _reloadBarColor();
}

void reloadBarColor({bool op = false}) {
  _reloadBarColor(op: op);
}

void _reloadBarColor({bool op = false}) {
  final isDark = theme == "2" ||
      (theme == "0" &&
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark);
  final navigationColor = op
      ? Colors.transparent
      : isDark
          ? Colors.black87
          : Colors.white;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: navigationColor,
    systemNavigationBarIconBrightness:
        isDark ? Brightness.light : Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  ));
}

final themeEvent = Event();

Widget themeSetting(BuildContext context) {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        leading: const Icon(Icons.palette_outlined),
        onTap: () async {
          await chooseTheme(context);
          setState(() => {});
        },
        title: Text(context.l10n.tr("主题", en: "Theme")),
        subtitle: Text(themeName(context)),
      );
    },
  );
}

Widget glassThemeSetting(BuildContext context) {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return ListTile(
        leading: const Icon(Icons.blur_on_rounded),
        onTap: () async {
          await chooseGlassTheme(context);
          setState(() {});
        },
        title: Text(context.l10n.tr("玻璃主题", en: "Glass theme")),
        subtitle: Text(glassThemeName(context)),
      );
    },
  );
}
