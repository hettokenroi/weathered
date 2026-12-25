import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../data/vietnam.dart';
import '../data/weather_api.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import 'preview_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  Timer? _wait;
  int _turn = 0;
  List<Place> _local = const [];
  List<Place> _online = const [];
  bool _searching = false;
  bool _failed = false;

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _onChanged(String value) async {
    final query = value.trim();
    final turn = ++_turn;
    _wait?.cancel();
    final index = await ref.read(placeIndexProvider.future);
    if (!mounted || turn != _turn) return;
    setState(() {
      _local = index.search(query);
      _online = const [];
      _failed = false;
      // Chữ quá ngắn thì OpenWeather trả về toàn nơi không liên quan.
      _searching = query.length >= 3;
    });
    if (!_searching) return;
    // Chờ ngừng gõ rồi mới hỏi OpenWeather, để tìm nơi không có sẵn.
    _wait = Timer(const Duration(milliseconds: 450), () async {
      var found = const <Place>[];
      var failed = false;
      try {
        found = await ref
            .read(weatherApiProvider)
            .search(query, index.countries);
      } on WeatherFailure {
        failed = true;
      }
      if (!mounted || turn != _turn) return;
      setState(() {
        _online = [];
        for (final place in found) {
          if (_matches(place, query) &&
              !_shown(place, _local) &&
              !_shown(place, _online)) {
            _online.add(place);
          }
        }
        _failed = failed;
        _searching = false;
      });
    });
  }

  // OpenWeather hay trả về nơi không liên quan khi chữ gõ còn dở.
  static bool _matches(Place place, String query) {
    final words = foldAccents(query).split(RegExp(r'[\s,]+'));
    final name = foldAccents(
      '${place.name} ${place.englishName} ${place.subtitle}',
    );
    return words.every((word) => word.isEmpty || name.contains(word));
  }

  // Cùng tên mà ở sát nhau, hoặc dòng phụ giống hệt thì coi là một nơi.
  static bool _shown(Place place, List<Place> others) => others.any(
    (other) =>
        foldAccents(other.label) == foldAccents(place.label) &&
        (other.subtitle == place.subtitle ||
            (other.lat - place.lat).abs() < 0.12 &&
                (other.lon - place.lon).abs() < 0.12),
  );

  Future<void> _open(Place place) async {
    ref.read(userProvider.notifier).addRecent(place);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PreviewScreen(place: place),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = sideInset(context);
    final typed = _text.text.trim().isNotEmpty;
    final results = [..._local, ..._online];
    final recent = ref.watch(userProvider.select((user) => user.recent));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 8, inset, 8),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: true,
                      onChanged: _onChanged,
                      textInputAction: TextInputAction.search,
                      textCapitalization: TextCapitalization.words,
                      autocorrect: false,
                      style: AppText.body.copyWith(
                        color: AppColors.textPrimary,
                      ),
                      cursorColor: AppColors.link,
                      decoration: InputDecoration(
                        hintText: tr('Tìm thành phố', 'Search for a city'),
                        hintStyle: AppText.body.tertiary,
                        filled: true,
                        fillColor: AppColors.surfaceGroup,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(left: 12, right: 8),
                          child: UiIcon(
                            UiArt.search,
                            size: 18,
                            color: AppColors.textTertiary,
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(),
                        suffixIcon: _text.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: tr('Xoá chữ', 'Clear text'),
                                onPressed: () {
                                  _text.clear();
                                  _onChanged('');
                                },
                                icon: const UiIcon(
                                  UiArt.close,
                                  size: 16,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  TextAction(
                    tr('Hủy', 'Cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  inset + 4,
                  4,
                  inset + 4,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  if (typed) ...[
                    ..._rows(results),
                    if (_searching)
                      _Note(tr('Đang tìm thêm', 'Searching for more'))
                    else if (results.isEmpty)
                      _Note(
                        _failed
                            ? tr(
                                'Chưa tìm thêm được. Bạn kiểm tra mạng rồi gõ '
                                    'lại.',
                                'Couldn’t search further. Check your '
                                    'connection and type again.',
                              )
                            : tr(
                                'Không thấy nơi nào tên '
                                    '“${_text.text.trim()}”. Bạn thử gõ tên '
                                    'đầy đủ, hoặc tên tỉnh.',
                                'No place found for '
                                    '“${_text.text.trim()}”. Try the full '
                                    'name, or the name of the province.',
                              ),
                      ),
                  ] else if (recent.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        tr('Tìm gần đây', 'Recent searches'),
                        style: AppText.smallBold.tertiary,
                      ),
                    ),
                    ..._rows(recent),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _rows(List<Place> places) => [
    for (final (index, place) in places.indexed) ...[
      if (index > 0) const CardDivider(),
      InkWell(
        onTap: () => _open(place),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(place.label, style: AppText.row),
              if (place.subtitle.isNotEmpty)
                Text(place.subtitle, style: AppText.small.tertiary),
            ],
          ),
        ),
      ),
    ],
  ];
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(text, style: AppText.small.tertiary),
  );
}
