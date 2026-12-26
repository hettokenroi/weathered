# Weathered

A weather app built with Flutter and Riverpod, using data from OpenWeather and Open-Meteo. Version 2.0 rebuilt the whole interface in the style of the iPhone Weather app.

![App screens: weather, details, moon, maps and city list](design/screenshots.webp)

## Features

- Current weather, an hourly forecast and a 10-day forecast for your location and your saved cities.
- Air quality, UV, wind, sun, moon, humidity, visibility and pressure.
- Tap a card to open day-by-day charts for temperature, UV, wind, rain, humidity, visibility and pressure. Touch a chart to read it hour by hour.
- Temperature and rainfall compared with the past 10 years.
- Moon details: illumination, moonrise and moonset, lunar calendar date, and a full-month moon calendar. Drag the ruler to see other days.
- Maps for rain, temperature, wind and clouds, with a playable 24-hour forecast.
- An animated sky with drifting clouds, stars, the moon, rain and snow, and zoom transitions between screens. The app stays still when the device is set to reduce motion.
- City search by Vietnamese or English name, with or without accents.
- Rain alerts and a morning forecast notification. Phones only.
- Vietnamese and English, switchable on the first screen or in Settings. Vietnamese is the default.
- The last downloaded forecast stays available offline.
- Sign in with Google or email to keep your cities and units in sync across devices. Everything else works without an account.

## Running the app

1. Install Flutter 3.50 or later, then run `flutter pub get`.
2. Create an API key at [OpenWeather](https://openweathermap.org/api) and subscribe to One Call API 3.0. Open-Meteo needs no key.
3. Create `lib/src/api/api_key.dart` containing `const String apiKey = 'your key';`. The file is already in `.gitignore`; don't commit it.
4. Run `flutter run`.

To view the web version, run `flutter build web --release`, then `python tool/xem_web.py`, and open http://localhost:8765.

Run the tests with `flutter test`.

## Sign-in and Firebase

- The app uses Firebase Authentication for sign-in and Cloud Firestore for storage. Each user has one `users/{uid}` document holding their cities and units. Device location, search history, language and notification settings stay on the device.
- The Firebase project is `weathered-vn`, with its database in Singapore. Its configuration is in `lib/src/data/firebase_options.dart`. If `firebaseOptions` returns `null`, the app still runs, just without sign-in.
- Access rules are in `firestore.rules`: users can only read and change their own data. After editing them, run `firebase deploy --only firestore:rules --project weathered-vn`.
- Google sign-in on Android needs the SHA-1 of the signing key. The current key is registered. If you change it, add the new SHA-1 to the Android app in the Firebase project.
- Google sign-in on the web only works on domains listed under Authorized domains in Firebase Authentication.

If you use this code for your own app, create your own Firebase project and replace the values in `firebase_options.dart`.

To try it without touching real data:

1. Run `firebase emulators:start --project demo-weathered`.
2. Run `flutter run --dart-define=FIREBASE_EMULATOR=true`.

## Data sources

- OpenWeather provides the main numbers: current conditions, the next 48 hours and the next 8 days.
- [Open-Meteo](https://open-meteo.com/) fills in the rest: earlier hours of today, days 9 and 10, hourly data for later days, the 10-year averages and the hourly maps. If it can't be reached, the app still runs without those parts.
- Open-Meteo is free for non-commercial use, up to 10,000 calls a day per device. Loading the map once counts as 165 calls.
- Coordinates sent to Open-Meteo are rounded to about 1 km.

## Languages

- On-screen text is written as `tr('Vietnamese', 'English')`, defined in `lib/src/utils/language.dart`. New text needs both languages.
- City names are stored in Vietnamese and converted to English for display. English names of countries and places abroad are in `lib/src/data/english_names.dart`.
- `test/language_test.dart` opens the screens in English and fails if any Vietnamese text is left.

## Project structure

| Folder | Contents |
| --- | --- |
| `lib/src/data` | API calls, storage, location, notifications |
| `lib/src/state` | App state (Riverpod) |
| `lib/src/screens` | Screens |
| `lib/src/widgets` | Cards, charts, sky, map |
| `assets/data` | City list and land shapes, bundled with the app |
| `assets/sky` | Cloud and moon images, drawn by `tool/tao_anh_troi.py` |
| `tool` | Scripts that draw the sky images and the app icon, and serve the web build |
| `design` | Screenshots, the design image, and the plugin that builds the Figma file |

Code comments and commit messages are in Vietnamese.

## Origin

This app started from [Weathered](https://github.com/xkaper001/Weathered) by [xkaper001](https://github.com/xkaper001) and [TheNoob51](https://github.com/TheNoob51), mentored by [Sparsh-R17](https://github.com/Sparsh-R17) and [Akash5336](https://github.com/Akash5336). Since version 2.0, the interface, data layer and artwork have been rebuilt.

## Credits

- Weather data: [OpenWeather](https://openweathermap.org/) and [Open-Meteo](https://open-meteo.com/) (CC BY 4.0)
- City list and land shapes: [Natural Earth](https://www.naturalearthdata.com/)
- Font: [Inter](https://rsms.me/inter/), SIL Open Font License (`assets/fonts/Inter-LICENSE.txt`)
- Interface icons: [Lucide](https://lucide.dev/), ISC License (`design/LUCIDE-LICENSE.txt`)
