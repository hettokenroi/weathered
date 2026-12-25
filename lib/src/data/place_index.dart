import 'dart:convert';

import 'package:flutter/services.dart';

import 'user_data.dart';
import 'vietnam.dart';

/// Danh sách thành phố có sẵn trong app (Natural Earth, dùng tự do), xếp từ
/// đông dân nhất. Nhờ nó mà gõ vài chữ là có gợi ý ngay, kể cả khi mất mạng.
class PlaceIndex {
  PlaceIndex._(this.countries, this._entries);

  factory PlaceIndex.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final countries = (json['countries'] as Map).cast<String, String>();
    return PlaceIndex._(countries, [
      for (final row in json['places'] as List)
        _Entry(
          Place(
            name: row[0] as String,
            region: row[3] as String,
            country: countries[row[2]] ?? '',
            lat: (row[4] as num).toDouble(),
            lon: (row[5] as num).toDouble(),
          ),
          '${foldAccents(row[0] as String)} ${foldAccents(row[1] as String)}',
          isVietnam: row[2] == 'VN',
        ),
    ]);
  }

  static Future<PlaceIndex> load() async =>
      PlaceIndex.parse(await rootBundle.loadString('assets/data/places.json'));

  final Map<String, String> countries;
  final List<_Entry> _entries;

  /// Các thành phố, từ đông dân đến ít dân.
  Iterable<Place> get places => _entries.map((entry) => entry.place);

  /// Tìm theo đầu chữ, không cần dấu. Thành phố Việt Nam lên trước.
  List<Place> search(String query, {int limit = 8}) {
    final text = foldAccents(query).trim();
    if (text.isEmpty) return const [];
    final buckets = List.generate(4, (_) => <Place>[]);
    for (final entry in _entries) {
      final starts = entry.search.startsWith(text);
      if (!starts && !entry.search.contains(' $text')) continue;
      buckets[(entry.isVietnam ? 0 : 2) + (starts ? 0 : 1)].add(entry.place);
    }
    return buckets.expand((places) => places).take(limit).toList();
  }
}

class _Entry {
  const _Entry(this.place, this.search, {required this.isVietnam});
  final Place place;
  final String search;
  final bool isVietnam;
}
