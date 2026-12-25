import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_key.dart';
import '../data/user_data.dart';
import '../theme.dart';
import 'common.dart';
import 'icons.dart';
import 'land_layer.dart';

/// Các lớp thời tiết của OpenWeather và bảng màu để làm chú giải.
enum WeatherLayer {
  rain(
    'precipitation_new',
    'Mưa',
    'Lượng mưa',
    [Color(0xFF3A5DFF), Color(0xFF3F7BFF), Color(0xFF49B6E8)],
    ['Rất lớn', 'Lớn', 'Vừa', 'Nhẹ'],
  ),
  temperature('temp_new', 'Nhiệt độ', 'Nhiệt độ', [
    Color(0xFFFC8014),
    Color(0xFFFFF028),
    Color(0xFFC2FF28),
    Color(0xFF20C4E8),
  ], []),
  wind(
    'wind_new',
    'Gió',
    'Gió',
    [Color(0xFF7A4FC0), Color(0xFFB364BC), Color(0xFFEECECE)],
    ['Bão', 'Mạnh', 'Vừa', 'Nhẹ'],
  ),
  clouds(
    'clouds_new',
    'Mây',
    'Mây',
    [Color(0xFFF2F4F8), Color(0xFF9FB0BA), Color(0xFF4A6671)],
    ['Kín trời', 'Nhiều', 'Vừa', 'Ít'],
  );

  const WeatherLayer(
    this.path,
    this.label,
    this.legend,
    this.colors,
    this.levels,
  );

  final String path;
  final String label;
  final String legend;

  /// Từ nhiều đến ít.
  final List<Color> colors;
  final List<String> levels;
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
    semanticLabel: 'Mở bản đồ lượng mưa',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const CardLabel(UiArt.umbrella, 'Lượng mưa'),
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
                                place.name,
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
