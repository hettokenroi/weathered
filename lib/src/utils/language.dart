enum AppLanguage {
  vi('Tiếng Việt', 'VIE'),
  en('English', 'ENG');

  const AppLanguage(this.label, this.short);
  final String label;
  final String short;
}

AppLanguage language = AppLanguage.vi;

String tr(String vi, String en) => language == AppLanguage.vi ? vi : en;
