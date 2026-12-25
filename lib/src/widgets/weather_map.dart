import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_key.dart';
import '../data/user_data.dart';
import '../theme.dart';
import '../utils/language.dart';
import 'common.dart';
import 'icons.dart';
import 'land_layer.dart';

/// Các lớp thời tiết của OpenWeather và bảng màu để làm chú giải.
enum WeatherLayer {
  rain('precipitation_new', [
    Color(0xFF3A5DFF),
    Color(0xFF3F7BFF),
    Color(0xFF49B6E8),
  ]),
  temperature('temp_new', [
    Color(0xFFFC8014),
    Color(0xFFFFF028),
    Color(0xFFC2FF28),
    Color(0xFF20C4E8),
  ]),
  wind('wind_new', [Color(0xFF7A4FC0), Color(0xFFB364BC), Color(0xFFEECECE)]),
  clouds('clouds_new', [
    Color(0xFFF2F4F8),
    Color(0xFF9FB0BA),
    Color(0xFF4A6671),
  ]);

  const WeatherLayer(this.path, this.colors);

  final String path;

  /// Từ nhiều đến ít.
  final List<Color> colors;

  String get label => switch (this) {
    rain => tr('Mưa', 'Rain'),
    temperature => tr('Nhiệt độ', 'Temp'),
    wind => tr('Gió', 'Wind'),
    clouds => tr('Mây', 'Clouds'),
  };

  String get legend => switch (this) {
    rain => tr('Lượng mưa', 'Precipitation'),
    temperature => tr('Nhiệt độ', 'Temperature'),
    _ => label,
  };

  /// Tên các mức, cũng từ nhiều đến ít. Nhiệt độ thì dùng số.
  List<String> get levels => switch (this) {
    rain => [
      tr('Rất lớn', 'Very heavy'),
      tr('Lớn', 'Heavy'),
      tr('Vừa', 'Moderate'),
      tr('Nhẹ', 'Light'),
    ],
    temperature => const [],
    wind => [
      tr('Bão', 'Storm'),
      tr('Mạnh', 'Strong'),
      tr('Vừa', 'Moderate'),
      tr('Nhẹ', 'Light'),
    ],
    clouds => [
      tr('Kín trời', 'Overcast'),
      tr('Nhiều', 'Mostly'),
      tr('Vừa', 'Partly'),
      tr('Ít', 'Few'),
    ],
  };
}

/// Ô bản đồ của OpenWeather. Test thay bằng nguồn trống.
final tileProviderFactory = Provider<TileProvider Function()>(
  (ref) =>
      () => NetworkTileProvider(silenceExceptions: true),
);

// Lớp mưa gốc rất nhạt trên nền tối, nên đổi màu theo độ đậm của nó:
// mưa nhẹ xanh nhạt, mưa lớn xanh đậm.
const _rainTint = ColorFilter.matrix([
  0, 0, 0, -0.098, 80.5, //
  0, 0, 0, -0.578, 226, //
  0, 0, 0, 0.2255, 214.7, //
  0, 0, 0, 1.3, 0,
]);

class WeatherTiles extends ConsumerStatefulWidget {
  // Mỗi lớp một khoá riêng, vì nguồn ảnh bị đóng cùng với lớp cũ khi đổi lớp.
  WeatherTiles(this.layer) : super(key: ValueKey(layer));
  final WeatherLayer layer;

  @override
  ConsumerState<WeatherTiles> createState() => _WeatherTilesState();
}

class _WeatherTilesState extends ConsumerState<WeatherTiles> {
  late final TileProvider _provider = ref.read(tileProviderFactory)();

  @override
  Widget build(BuildContext context) {
    final tiles = TileLayer(
      urlTemplate:
          'https://tile.openweathermap.org/map/${widget.layer.path}'
          '/{z}/{x}/{y}.png?appid=$apiKey',
      tileProvider: _provider,
      userAgentPackageName: 'com.sonbaokhang.weathered',
      maxNativeZoom: 9,
    );
    return IgnorePointer(
      child: widget.layer == WeatherLayer.rain
          ? ColorFiltered(colorFilter: _rainTint, child: tiles)
          : tiles,
    );
  }
}

/// Bản đồ mưa nhỏ ở màn chính, bấm vào để mở bản đồ lớn.
class RainMapCard extends StatelessWidget {
  const RainMapCard({
    super.key,
    required this.place,
    required this.temperature,
    this.onTap,
  });

  final Place place;
  final String temperature;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    onTap: onTap,
    semanticLabel: tr('Mở bản đồ lượng mưa', 'Open the precipitation map'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        CardLabel(UiArt.umbrella, tr('Lượng mưa', 'Precipitation')),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 190,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: Stack(
                  children: [
                    FlutterMap(
                      key: ValueKey(place.key),
                      options: MapOptions(
                        initialCenter: LatLng(place.lat, place.lon),
                        initialZoom: 6.6,
                        backgroundColor: AppColors.mapSea,
                        backgroundGridOptions: null,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.none,
                        ),
                      ),
                      children: [
                        const LandLayer(),
                        WeatherTiles(WeatherLayer.rain),
                      ],
                    ),
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.textPrimary,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Text(
                              temperature,
                              style: AppText.smallBold.copyWith(
                                color: AppColors.textOnLight,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                place.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(
                                  color: AppColors.textOnLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
