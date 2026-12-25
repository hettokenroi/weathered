import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_key.dart';
import '../data/open_meteo.dart';
import '../data/user_data.dart';
import '../theme.dart';
import '../utils/language.dart';
import 'common.dart';
import 'icons.dart';
import 'land_layer.dart';
import 'sticky_card.dart';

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

  /// Số liệu tương ứng trong lưới dự báo.
  GridField get field => GridField.values[index];

  /// Màu theo giá trị trên lớp dự báo, từ ít đến nhiều.
  List<(double, Color)> get ramp => switch (this) {
    // Lượng mưa mỗi giờ, tính bằng mm.
    rain => const [
      (0.08, Color(0x006FB6FF)),
      (0.35, Color(0x8C6FB6FF)),
      (1.5, Color(0xBF3F7BFF)),
      (4, Color(0xCC6A4DF0)),
      (9, Color(0xD9B146E8)),
      (20, Color(0xE6FFD84A)),
    ],
    temperature => const [
      (-15, Color(0x99845EF0)),
      (0, Color(0x9947A6F5)),
      (10, Color(0x9943D3D0)),
      (20, Color(0x997CDB7B)),
      (28, Color(0x99FFD24D)),
      (36, Color(0xA6FF7A3A)),
      (44, Color(0xB3E8354B)),
    ],
    // Mét trên giây.
    wind => const [
      (0.5, Color(0x0063D2E6)),
      (4, Color(0x7363D2E6)),
      (9, Color(0xA65A8CFF)),
      (16, Color(0xBFA55CF0)),
      (26, Color(0xD9FF6FB1)),
    ],
    // Phần trăm trời có mây.
    clouds => const [
      (10, Color(0x00FFFFFF)),
      (50, Color(0x52DDE6F0)),
      (100, Color(0xB3F2F5FA)),
    ],
  };

  /// Giá trị ứng với từng dòng chú giải, từ trên xuống.
  List<double> get levelValues => switch (this) {
    rain => const [16, 8, 4, 1],
    temperature => const [30, 20, 10, 0],
    wind => const [25, 13, 7, 3],
    clouds => const [100, 75, 50, 25],
  };

  Color colorOf(double value) {
    final ramp = this.ramp;
    if (value <= ramp.first.$1) return ramp.first.$2;
    for (var i = 1; i < ramp.length; i++) {
      final (to, color) = ramp[i];
      if (value > to) continue;
      final (from, before) = ramp[i - 1];
      return Color.lerp(before, color, (value - from) / (to - from))!;
    }
    return ramp.last.$2;
  }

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
    this.mapKey,
    this.onTap,
  });

  final Place place;
  final String temperature;

  /// Để biết bản đồ nằm ở đâu lúc nở ra thành màn hình lớn.
  final Key? mapKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => StickyCard(
    onTap: onTap,
    semanticLabel: tr('Mở bản đồ lượng mưa', 'Open the precipitation map'),
    header: CardLabel(UiArt.map, tr('Bản đồ mưa', 'Rain map')),
    child: ClipRRect(
      key: mapKey,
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
  );
}
