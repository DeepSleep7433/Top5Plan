import 'package:flutter/material.dart';

class T5Palette extends ThemeExtension<T5Palette> {
  const T5Palette({
    required this.canvas,
    required this.surface,
    required this.elevated,
    required this.sunken,
    required this.hover,
    required this.active,
    required this.text,
    required this.secondary,
    required this.muted,
    required this.border,
    required this.control,
    required this.primary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.onPrimary,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.successFg,
    required this.successBg,
    required this.warningFg,
    required this.warningBg,
    required this.dangerFg,
    required this.dangerBg,
    required this.inputBg,
    required this.sidebarBg,
    required this.statusbarBg,
    required this.statusbarFg,
    required this.navSelectedBg,
    required this.navSelectedFg,
  });

  final Color canvas;
  final Color surface;
  final Color elevated;
  final Color sunken;
  final Color hover;
  final Color active;
  final Color text;
  final Color secondary;
  final Color muted;
  final Color border;
  final Color control;
  final Color primary;
  final Color primaryHover;
  final Color primaryPressed;
  final Color onPrimary;
  final Color primarySoft;
  final Color onPrimarySoft;
  final Color successFg;
  final Color successBg;
  final Color warningFg;
  final Color warningBg;
  final Color dangerFg;
  final Color dangerBg;
  final Color inputBg;
  final Color sidebarBg;
  final Color statusbarBg;
  final Color statusbarFg;
  final Color navSelectedBg;
  final Color navSelectedFg;

  static T5Palette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<T5Palette>() ??
        AppColorPreset.mist.paletteFor(theme.brightness);
  }

  @override
  T5Palette copyWith({
    Color? canvas,
    Color? surface,
    Color? elevated,
    Color? sunken,
    Color? hover,
    Color? active,
    Color? text,
    Color? secondary,
    Color? muted,
    Color? border,
    Color? control,
    Color? primary,
    Color? primaryHover,
    Color? primaryPressed,
    Color? onPrimary,
    Color? primarySoft,
    Color? onPrimarySoft,
    Color? successFg,
    Color? successBg,
    Color? warningFg,
    Color? warningBg,
    Color? dangerFg,
    Color? dangerBg,
    Color? inputBg,
    Color? sidebarBg,
    Color? statusbarBg,
    Color? statusbarFg,
    Color? navSelectedBg,
    Color? navSelectedFg,
  }) {
    return T5Palette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      sunken: sunken ?? this.sunken,
      hover: hover ?? this.hover,
      active: active ?? this.active,
      text: text ?? this.text,
      secondary: secondary ?? this.secondary,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      control: control ?? this.control,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimarySoft: onPrimarySoft ?? this.onPrimarySoft,
      successFg: successFg ?? this.successFg,
      successBg: successBg ?? this.successBg,
      warningFg: warningFg ?? this.warningFg,
      warningBg: warningBg ?? this.warningBg,
      dangerFg: dangerFg ?? this.dangerFg,
      dangerBg: dangerBg ?? this.dangerBg,
      inputBg: inputBg ?? this.inputBg,
      sidebarBg: sidebarBg ?? this.sidebarBg,
      statusbarBg: statusbarBg ?? this.statusbarBg,
      statusbarFg: statusbarFg ?? this.statusbarFg,
      navSelectedBg: navSelectedBg ?? this.navSelectedBg,
      navSelectedFg: navSelectedFg ?? this.navSelectedFg,
    );
  }

  @override
  T5Palette lerp(ThemeExtension<T5Palette>? other, double t) {
    if (other is! T5Palette) return this;
    return T5Palette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      sunken: Color.lerp(sunken, other.sunken, t)!,
      hover: Color.lerp(hover, other.hover, t)!,
      active: Color.lerp(active, other.active, t)!,
      text: Color.lerp(text, other.text, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      control: Color.lerp(control, other.control, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primaryPressed: Color.lerp(primaryPressed, other.primaryPressed, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimarySoft: Color.lerp(onPrimarySoft, other.onPrimarySoft, t)!,
      successFg: Color.lerp(successFg, other.successFg, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      warningFg: Color.lerp(warningFg, other.warningFg, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      dangerFg: Color.lerp(dangerFg, other.dangerFg, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      sidebarBg: Color.lerp(sidebarBg, other.sidebarBg, t)!,
      statusbarBg: Color.lerp(statusbarBg, other.statusbarBg, t)!,
      statusbarFg: Color.lerp(statusbarFg, other.statusbarFg, t)!,
      navSelectedBg: Color.lerp(navSelectedBg, other.navSelectedBg, t)!,
      navSelectedFg: Color.lerp(navSelectedFg, other.navSelectedFg, t)!,
    );
  }
}

extension T5PaletteContext on BuildContext {
  T5Palette get palette => T5Palette.of(this);
}

enum AppColorPreset {
  mist(
    label: '雾蓝',
    light: T5Palette(
      canvas: Color(0xFFF2F5F8),
      surface: Color(0xFFFAFCFE),
      elevated: Color(0xFFFDFEFF),
      sunken: Color(0xFFE8EEF3),
      hover: Color(0xFFE5EDF4),
      active: Color(0xFFD9E6F0),
      text: Color(0xFF243442),
      secondary: Color(0xFF516575),
      muted: Color(0xFF586B7B),
      border: Color(0xFFD2DDE6),
      control: Color(0xFF748797),
      primary: Color(0xFF3F6F95),
      primaryHover: Color(0xFF355F82),
      primaryPressed: Color(0xFF2B506F),
      onPrimary: Color(0xFFF8FBFE),
      primarySoft: Color(0xFFDCEAF6),
      onPrimarySoft: Color(0xFF2D5C80),
      successFg: Color(0xFF256B4E),
      successBg: Color(0xFFE6F2EB),
      warningFg: Color(0xFF79521A),
      warningBg: Color(0xFFFBF0D9),
      dangerFg: Color(0xFFAD3444),
      dangerBg: Color(0xFFFCEBED),
      inputBg: Color(0xFFE8EEF3),
      sidebarBg: Color(0xFFE8EEF3),
      statusbarBg: Color(0xFFFAFCFE),
      statusbarFg: Color(0xFF243442),
      navSelectedBg: Color(0xFFDCEAF6),
      navSelectedFg: Color(0xFF2D5C80),
    ),
    dark: T5Palette(
      canvas: Color(0xFF151C23),
      surface: Color(0xFF1E2832),
      elevated: Color(0xFF283541),
      sunken: Color(0xFF11181F),
      hover: Color(0xFF2A3947),
      active: Color(0xFF304457),
      text: Color(0xFFE0E8F0),
      secondary: Color(0xFFB5C3CF),
      muted: Color(0xFF92A5B6),
      border: Color(0xFF3A4B5A),
      control: Color(0xFF71889B),
      primary: Color(0xFF9ABDE0),
      primaryHover: Color(0xFFB0CCE7),
      primaryPressed: Color(0xFF84AACD),
      onPrimary: Color(0xFF172B3E),
      primarySoft: Color(0xFF2B4258),
      onPrimarySoft: Color(0xFFC3DEF5),
      successFg: Color(0xFF9BD4B1),
      successBg: Color(0xFF203C2E),
      warningFg: Color(0xFFE4C27A),
      warningBg: Color(0xFF45371F),
      dangerFg: Color(0xFFF1A5AF),
      dangerBg: Color(0xFF492A31),
      inputBg: Color(0xFF11181F),
      sidebarBg: Color(0xFF11181F),
      statusbarBg: Color(0xFF1E2832),
      statusbarFg: Color(0xFFE0E8F0),
      navSelectedBg: Color(0xFF2B4258),
      navSelectedFg: Color(0xFFC3DEF5),
    ),
  ),
  sakura(
    label: '樱粉',
    light: T5Palette(
      canvas: Color(0xFFF8F3F5),
      surface: Color(0xFFFFFAFC),
      elevated: Color(0xFFFFFCFD),
      sunken: Color(0xFFF1E7EC),
      hover: Color(0xFFF4E4EB),
      active: Color(0xFFEDD5DF),
      text: Color(0xFF3E2D35),
      secondary: Color(0xFF705660),
      muted: Color(0xFF795E69),
      border: Color(0xFFE5D3DC),
      control: Color(0xFF9B7787),
      primary: Color(0xFFA3476C),
      primaryHover: Color(0xFF8E3C5D),
      primaryPressed: Color(0xFF79324F),
      onPrimary: Color(0xFFFFF9FB),
      primarySoft: Color(0xFFF8DDE8),
      onPrimarySoft: Color(0xFF823753),
      successFg: Color(0xFF256B4E),
      successBg: Color(0xFFE6F2EB),
      warningFg: Color(0xFF79521A),
      warningBg: Color(0xFFFBF0D9),
      dangerFg: Color(0xFFAD3444),
      dangerBg: Color(0xFFFCEBED),
      inputBg: Color(0xFFF1E7EC),
      sidebarBg: Color(0xFFF1E7EC),
      statusbarBg: Color(0xFFFFFAFC),
      statusbarFg: Color(0xFF3E2D35),
      navSelectedBg: Color(0xFFF8DDE8),
      navSelectedFg: Color(0xFF823753),
    ),
    dark: T5Palette(
      canvas: Color(0xFF211A1E),
      surface: Color(0xFF2D242A),
      elevated: Color(0xFF3A2E36),
      sunken: Color(0xFF191317),
      hover: Color(0xFF402F39),
      active: Color(0xFF4B3542),
      text: Color(0xFFEFDDE5),
      secondary: Color(0xFFCEB8C3),
      muted: Color(0xFFB097A5),
      border: Color(0xFF55404C),
      control: Color(0xFF947788),
      primary: Color(0xFFE6A6BF),
      primaryHover: Color(0xFFEFC0D2),
      primaryPressed: Color(0xFFD88DAB),
      onPrimary: Color(0xFF3D2030),
      primarySoft: Color(0xFF513341),
      onPrimarySoft: Color(0xFFF5CDDE),
      successFg: Color(0xFF9BD4B1),
      successBg: Color(0xFF203C2E),
      warningFg: Color(0xFFE4C27A),
      warningBg: Color(0xFF45371F),
      dangerFg: Color(0xFFF1A5AF),
      dangerBg: Color(0xFF492A31),
      inputBg: Color(0xFF191317),
      sidebarBg: Color(0xFF191317),
      statusbarBg: Color(0xFF2D242A),
      statusbarFg: Color(0xFFEFDDE5),
      navSelectedBg: Color(0xFF513341),
      navSelectedFg: Color(0xFFF5CDDE),
    ),
  ),
  amber(
    label: '暖琥珀',
    light: T5Palette(
      canvas: Color(0xFFF8F5EE),
      surface: Color(0xFFFFFCF6),
      elevated: Color(0xFFFFFDF8),
      sunken: Color(0xFFEFE9DD),
      hover: Color(0xFFF2E9D7),
      active: Color(0xFFEADCC1),
      text: Color(0xFF3B3225),
      secondary: Color(0xFF6B5C46),
      muted: Color(0xFF73634B),
      border: Color(0xFFE2D7C3),
      control: Color(0xFF947F60),
      primary: Color(0xFF855D23),
      primaryHover: Color(0xFF75511D),
      primaryPressed: Color(0xFF614217),
      onPrimary: Color(0xFFFFFBF2),
      primarySoft: Color(0xFFF3E3BF),
      onPrimarySoft: Color(0xFF715018),
      successFg: Color(0xFF256B4E),
      successBg: Color(0xFFE6F2EB),
      warningFg: Color(0xFF79521A),
      warningBg: Color(0xFFFBF0D9),
      dangerFg: Color(0xFFAD3444),
      dangerBg: Color(0xFFFCEBED),
      inputBg: Color(0xFFEFE9DD),
      sidebarBg: Color(0xFFEFE9DD),
      statusbarBg: Color(0xFFFFFCF6),
      statusbarFg: Color(0xFF3B3225),
      navSelectedBg: Color(0xFFF3E3BF),
      navSelectedFg: Color(0xFF715018),
    ),
    dark: T5Palette(
      canvas: Color(0xFF211E18),
      surface: Color(0xFF2C281F),
      elevated: Color(0xFF393327),
      sunken: Color(0xFF191610),
      hover: Color(0xFF40392B),
      active: Color(0xFF4C422F),
      text: Color(0xFFEEE5D4),
      secondary: Color(0xFFCABEA5),
      muted: Color(0xFFAC9D80),
      border: Color(0xFF534936),
      control: Color(0xFF91836A),
      primary: Color(0xFFDBB66F),
      primaryHover: Color(0xFFE8CA92),
      primaryPressed: Color(0xFFCAA35D),
      onPrimary: Color(0xFF34260F),
      primarySoft: Color(0xFF4D3F27),
      onPrimarySoft: Color(0xFFF3DDA7),
      successFg: Color(0xFF9BD4B1),
      successBg: Color(0xFF203C2E),
      warningFg: Color(0xFFE4C27A),
      warningBg: Color(0xFF45371F),
      dangerFg: Color(0xFFF1A5AF),
      dangerBg: Color(0xFF492A31),
      inputBg: Color(0xFF191610),
      sidebarBg: Color(0xFF191610),
      statusbarBg: Color(0xFF2C281F),
      statusbarFg: Color(0xFFEEE5D4),
      navSelectedBg: Color(0xFF4D3F27),
      navSelectedFg: Color(0xFFF3DDA7),
    ),
  );

  const AppColorPreset({
    required this.label,
    required this.light,
    required this.dark,
  });

  final String label;
  final T5Palette light;
  final T5Palette dark;

  T5Palette paletteFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static AppColorPreset fromName(String? name) => values.firstWhere(
        (e) => e.name == name,
        orElse: () => AppColorPreset.mist,
      );
}
