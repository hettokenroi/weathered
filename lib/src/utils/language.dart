/// Các thứ tiếng của app.
enum AppLanguage {
  vi('Tiếng Việt', 'VIE'),
  en('English', 'ENG');

  const AppLanguage(this.label, this.short);
  final String label;
  final String short;
}

/// Tiếng đang dùng. Chỉ [UserNotifier] gán, để luôn khớp với cài đặt.
AppLanguage language = AppLanguage.vi;

/// Chọn câu theo tiếng đang dùng.
String tr(String vi, String en) => language == AppLanguage.vi ? vi : en;
