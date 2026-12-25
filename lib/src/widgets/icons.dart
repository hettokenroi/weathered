import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../data/weather_models.dart';
import '../theme.dart';

/// Icon thời tiết tự vẽ cho app.
enum WeatherArt {
  sunny(
    '<circle cx="12" cy="12" r="5" fill="#FFC83D"/><path d="M12 2v1.6M12 20.4V22M4.93 4.93l1.1 1.1M17.97 17.97l1.1 1.1M2 12h1.6M20.4 12H22M6.03 17.97l-1.1 1.1M19.07 4.93l-1.1 1.1" stroke="#FFC83D" stroke-width="2" stroke-linecap="round"/>',
  ),
  moon(
    '<path d="M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401" fill="#D5DAF3"/>',
  ),
  cloudy(
    '<path transform="translate(7.4 .8) scale(.68)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#A9B7C9"/><path transform="translate(0 4) scale(.88)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/>',
  ),
  partlySunny(
    '<circle cx="16" cy="8.5" r="4.6" fill="#FFC83D"/><path d="M16 .9v1.2M8.9 3.2l.9.9M22 8.5h1.3M21 3.2l-.9.9" stroke="#FFC83D" stroke-width="1.7" stroke-linecap="round"/><path transform="translate(0 4) scale(.88)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/>',
  ),
  partlyMoon(
    '<path transform="translate(9 0) scale(.62)" d="M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401" fill="#D5DAF3"/><path transform="translate(0 4) scale(.88)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/>',
  ),
  rain(
    '<path transform="translate(1.2 -3) scale(.9)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/><path d="M7.6 17.4 6.4 21M12.6 17.4 11.4 21M17.6 17.4 16.4 21" stroke="#8AD4FF" stroke-width="1.9" stroke-linecap="round"/>',
  ),
  storm(
    '<path transform="translate(1.2 -3) scale(.9)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/><path d="M13 15.5 9.8 20h2.6l-1 3.4 3.8-4.8h-2.7l1.1-3.1z" fill="#FFC83D"/>',
  ),
  snow(
    '<path transform="translate(1.2 -3) scale(.9)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/><path d="M7 18.4v.01M12 18.4v.01M17 18.4v.01M9.5 21.8v.01M14.5 21.8v.01" stroke="#DDF1FF" stroke-width="2.4" stroke-linecap="round"/>',
  ),
  fog(
    '<path transform="translate(1.2 -3) scale(.9)" d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9" fill="#FFFFFF"/><path d="M5 18.2h14M8 21.6h8" stroke="#A9B7C9" stroke-width="1.9" stroke-linecap="round"/>',
  );

  const WeatherArt(this.body);
  final String body;

  static WeatherArt of(Condition condition) => switch (condition.kind) {
    SkyKind.clear => condition.isNight ? moon : sunny,
    SkyKind.partly => condition.isNight ? partlyMoon : partlySunny,
    SkyKind.cloudy => cloudy,
    SkyKind.rain => rain,
    SkyKind.storm => storm,
    SkyKind.snow => snow,
    SkyKind.fog => fog,
  };
}

class WeatherIcon extends StatelessWidget {
  const WeatherIcon(this.art, {super.key, this.size = 28, this.label});

  WeatherIcon.of(Condition condition, {super.key, this.size = 28})
    : art = WeatherArt.of(condition),
      label = condition.text;

  final WeatherArt art;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">'
    '${art.body}</svg>',
    width: size,
    height: size,
    semanticsLabel: label,
    excludeFromSemantics: label == null,
  );
}

/// Icon giao diện của bộ Lucide, giấy phép ISC.
enum UiArt {
  search('m21 21-4.34-4.34|M19 11a8 8 0 1 1-16 0 8 8 0 0 1 16 0z'),
  sunrise(
    'M12 3v6|M16 17a4 4 0 0 0-8 0|m19.07 9.93-1.41 1.41|M2 17h2|M20 17h2|M22 21H2|m4.93 9.93 1.41 1.41|m9 6 3-3 3 3',
  ),
  sunset(
    'M12 10V2|m4.93 10.93 1.41 1.41|M2 18h2|M20 18h2|m19.07 10.93-1.41 1.41|M22 22H2|m16 6-4 4-4-4|M16 18a4 4 0 0 0-8 0',
  ),
  clock('M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0z|M12 6v6l4 2'),
  list('M3 5h.01|M3 12h.01|M3 19h.01|M8 5h13|M8 12h13|M8 19h13'),
  map(
    'M14.106 5.553a2 2 0 0 0 1.788 0l3.659-1.83A1 1 0 0 1 21 4.619v12.764a1 1 0 0 1-.553.894l-4.553 2.277a2 2 0 0 1-1.788 0l-4.212-2.106a2 2 0 0 0-1.788 0l-3.659 1.83A1 1 0 0 1 3 19.381V6.618a1 1 0 0 1 .553-.894l4.553-2.277a2 2 0 0 1 1.788 0z|M15 5.764v15|M9 3.236v15',
  ),
  thermometer('M14 4v10.54a4 4 0 1 1-4 0V4a2 2 0 0 1 4 0'),
  eye(
    'M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0|M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
  ),
  calendar(
    'M8 2v3|M16 2v3|M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z|M3 9h18|M8 13h.01|M12 13h.01|M16 13h.01|M8 17h.01|M12 17h.01|M16 17h.01',
  ),
  droplets(
    'M7 16.3c2.2 0 4-1.83 4-4.05 0-1.16-.57-2.26-1.71-3.19S7.29 6.75 7 5.3c-.29 1.45-1.14 2.84-2.29 3.76S3 11.1 3 12.25c0 2.22 1.8 4.05 4 4.05|M12.56 6.6A11 11 0 0 0 14 3.02c.5 2.5 2 4.9 4 6.5s3 3.5 3 5.5a6.98 6.98 0 0 1-11.91 4.97',
  ),
  wind(
    'M12.8 19.6A2 2 0 1 0 14 16H2|M17.5 8a2.5 2.5 0 1 1 2 4H2|M9.8 4.4A2 2 0 1 1 11 8H2',
  ),
  more('M12 12h.01|M19 12h.01|M5 12h.01'),
  gauge('m12 14 4-4|M3.34 19a10 10 0 1 1 17.32 0'),
  close('M18 6 6 18|m6 6 12 12'),
  navigation(
    'M10.03 15.76a3 3 0 0 0-1.8-1.8l-5.71-2.08a1 1 0 0 1 .1-1.8l17-7a1 1 0 0 1 1.3 1.3l-7 17a1 1 0 0 1-1.86-.04z',
  ),
  leaf(
    'M11 20a10 10 0 0 0 10-10 25.9 25.9 0 0 0-1.04-7.281 1 1 0 0 0-1.755-.325C15.833 5.5 13 5.5 9.8 6.1A7 7 0 0 0 11 20|M2 21a5 5 0 0 1 2.911-4.544C7.613 15.212 8.351 15.24 11 13',
  ),
  locate(
    'M2 12h3|M19 12h3|M12 2v3|M12 19v3|M19 12a7 7 0 1 1-14 0 7 7 0 0 1 14 0z|M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
  ),
  umbrella(
    'M12 13v7a2 2 0 0 0 4 0|M12 2v2|M20.992 13a1 1 0 0 0 .97-1.274 10.284 10.284 0 0 0-19.923 0A1 1 0 0 0 3 13z',
  ),
  chevron('m9 18 6-6-6-6'),
  user(
    'M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2|M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0z',
  ),
  moon(
    'M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401',
  ),
  sun(
    'M16 12a4 4 0 1 1-8 0 4 4 0 0 1 8 0z|M12 2v2|M12 20v2|m4.93 4.93 1.41 1.41|m17.66 17.66 1.41 1.41|M2 12h2|M20 12h2|m6.34 17.66-1.41 1.41|m19.07 4.93-1.41 1.41',
  ),
  cloudOff(
    'm2 2 20 20|M5.782 5.782A7 7 0 0 0 9 19h8.5a4.5 4.5 0 0 0 1.307-.193|M21.532 16.5A4.5 4.5 0 0 0 17.5 10h-1.79A7.008 7.008 0 0 0 10 5.07',
  ),
  check('M20 6 9 17l-5-5'),
  down('m6 9 6 6 6-6'),
  // Tam giác được tô kín, xem [UiIcon].
  play('M8 5.5v13l10.5-6.5z'),
  pause('M8.5 5.5v13|M15.5 5.5v13'),
  chart('M3 3v16a2 2 0 0 0 2 2h16|m7 15 4-5 4 3 5-7'),
  arrowUp('M12 20V4|m5 11 7-7 7 7'),
  external(
    'M15 3h6v6|M10 14 21 3|M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6',
  );

  const UiArt(this.paths);
  final String paths;
}

class UiIcon extends StatelessWidget {
  const UiIcon(
    this.art, {
    super.key,
    this.size = 24,
    this.color = AppColors.textPrimary,
  });

  final UiArt art;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final width = switch (art) {
      UiArt.more || UiArt.list => 2.4,
      UiArt.pause => 4,
      _ => 2,
    };
    final fill = art == UiArt.play ? 'fill="#FFFFFF" ' : '';
    final paths = art.paths.split('|').map((d) => '<path d="$d"/>').join();
    return SvgPicture.string(
      '<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">'
      '<g ${fill}stroke="#FFFFFF" stroke-width="$width" stroke-linecap="round" '
      'stroke-linejoin="round">$paths</g></svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}
