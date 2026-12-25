import 'package:material_ui/material_ui.dart';

/// Màu lấy từ bản thiết kế, cùng tên với biến màu trong Figma.
abstract final class AppColors {
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xCCFFFFFF);
  static const textTertiary = Color(0xA3FFFFFF);
  static const textOnLight = Color(0xFF14213D);
  static const cardFill = Color(0x4D0A1524);
  static const divider = Color(0x29FFFFFF);
  static const track = Color(0x6B0A1524);
  static const surface = Color(0xFF0D111A);
  static const surfaceGroup = Color(0xFF1B2130);
  static const surfaceRaised = Color(0xFF2B3246);
  static const action = Color(0xFF2F6BDE);
  static const link = Color(0xFF8AB6FF);
  static const sun = Color(0xFFFFC83D);
  static const rain = Color(0xFF8AD4FF);
  static const danger = Color(0xFFD64550);

  /// Đỏ nhạt hơn để chữ nhỏ đọc rõ trên nền tối.
  static const dangerText = Color(0xFFFF8B93);
  static const mapSea = Color(0xFF12283B);
  static const mapLand = Color(0xFF35545F);
  static const mapBorder = Color(0x997E9AA3);
  static const mapPanel = Color(0xEB1B2A3D);
  static const markOutline = Color(0xFF2A3853);

  /// Thang màu từ tốt đến xấu, dùng cho không khí và UV.
  static const levels = [
    Color(0xFF5BD27B),
    Color(0xFFF4D74A),
    Color(0xFFFF9A3D),
    Color(0xFFEF4E5B),
    Color(0xFF9C4BD1),
  ];
  static const levelStops = [0.0, 0.3, 0.55, 0.8, 1.0];

  static const _tempRamp = [
    (8.0, Color(0xFF58B4F0)),
    (20.0, Color(0xFF86D98C)),
    (28.0, Color(0xFFFFC83D)),
    (36.0, Color(0xFFFF7A3A)),
  ];

  /// Màu của một mức nhiệt: xanh dương khi lạnh, cam khi nóng.
  static Color temperature(double celsius) {
    for (var i = 0; i < _tempRamp.length - 1; i++) {
      final (from, a) = _tempRamp[i];
      final (to, b) = _tempRamp[i + 1];
      if (celsius <= to || i == _tempRamp.length - 2) {
        return Color.lerp(a, b, ((celsius - from) / (to - from)).clamp(0, 1))!;
      }
    }
    return _tempRamp.last.$2;
  }
}

/// Kiểu chữ lấy từ bản thiết kế.
abstract final class AppText {
  static const hugeTemp = TextStyle(
    fontSize: 98,
    height: 104 / 98,
    fontWeight: FontWeight.w200,
    letterSpacing: -4,
  );
  static const cardTemp = TextStyle(
    fontSize: 48,
    height: 54 / 48,
    fontWeight: FontWeight.w300,
    letterSpacing: -2,
  );
  static const place = TextStyle(
    fontSize: 34,
    height: 42 / 34,
    letterSpacing: -0.6,
  );
  static const title = TextStyle(
    fontSize: 30,
    height: 38 / 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
  );
  static const figure = TextStyle(
    fontSize: 32,
    height: 40 / 32,
    letterSpacing: -0.6,
  );
  static const subtitle = TextStyle(
    fontSize: 20,
    height: 27 / 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
  );
  static const row = TextStyle(
    fontSize: 18,
    height: 25 / 18,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
  );
  // Ghi rõ letterSpacing 0, nếu không Material tự giãn chữ thêm.
  static const body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    letterSpacing: 0,
  );
  static const button = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const small = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: 0,
  );
  static const smallBold = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const caption = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
}

extension Tint on TextStyle {
  TextStyle get secondary => copyWith(color: AppColors.textSecondary);
  TextStyle get tertiary => copyWith(color: AppColors.textTertiary);
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Inter',
    colorScheme: const ColorScheme.dark(
      primary: AppColors.link,
      onPrimary: AppColors.textOnLight,
      surface: AppColors.surfaceGroup,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.surface,
    splashColor: const Color(0x14FFFFFF),
    highlightColor: const Color(0x0FFFFFFF),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: AppText.small.copyWith(
        fontFamily: 'Inter',
        color: AppColors.textPrimary,
      ),
      actionTextColor: AppColors.link,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
