import 'dart:convert';

import 'package:flutter/services.dart';

import 'user_data.dart';
import 'vietnam.dart';

class PlaceIndex {
  PlaceIndex._(this.countries, this._entries);

  factory PlaceIndex.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final countries = (json['countries'] as Map).cast<String, String>();
    return PlaceIndex._(countries, [
      for (final row in json['places'] as List)
        _Entry.of(
          Place(
            name: row[0] as String,
            region: row[3] as String,
            country: countries[row[2]] ?? '',
            lat: (row[4] as num).toDouble(),
            lon: (row[5] as num).toDouble(),
          ),
          row[1] as String,
          isVietnam: row[2] == 'VN',
        ),
    ]);
  }

  static Future<PlaceIndex> load() async =>
      PlaceIndex.parse(await rootBundle.loadString('assets/data/places.json'));

  final Map<String, String> countries;
  final List<_Entry> _entries;

  Iterable<Place> get places => _entries.map((entry) => entry.place);

  List<Place> search(String query, {int limit = 8}) {
    final text = foldAccents(query).trim();
    if (text.isEmpty) return const [];
    final buckets = List.generate(4, (_) => <Place>[]);
    for (final entry in _entries) {
      final starts = entry.names.any((name) => name.startsWith(text));
      if (!starts && !entry.names.any((name) => name.contains(' $text'))) {
        continue;
      }
      buckets[(entry.isVietnam ? 0 : 2) + (starts ? 0 : 1)].add(entry.place);
    }
    return buckets.expand((places) => places).take(limit).toList();
  }
}

class _Entry {
  _Entry.of(this.place, String otherName, {required this.isVietnam})
    : names = {
        foldAccents(place.name),
        foldAccents(place.englishName),
        foldAccents(otherName),
      }.where((name) => name.isNotEmpty).toList();

  final Place place;
  final List<String> names;
  final bool isVietnam;
}
