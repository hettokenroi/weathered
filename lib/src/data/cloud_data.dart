import 'dart:convert';

import 'user_data.dart';

typedef CloudData = Map<String, Object?>;

abstract interface class CloudStore {
  Future<CloudData?> load(String uid);

  Stream<CloudData> watch(String uid);

  Future<void> save(String uid, CloudData changes);
  Future<void> delete(String uid);
}

const _unitKeys = ['temp', 'wind', 'pressure', 'rain'];

CloudData toCloud(UserData user) {
  final settings = user.settings.toJson();
  return {
    'places': {
      for (final (order, place) in user.places.indexed)
        place.key: {...place.toJson(), 'order': order},
    },
    'units': {for (final key in _unitKeys) key: settings[key]},
  };
}

UserData withCloud(UserData user, CloudData cloud) => user.copyWith(
  places: _places(cloud),
  settings: AppSettings.fromJson({
    ...user.settings.toJson(),
    ..._map(cloud, 'units'),
  }),
);

UserData joinCloud(UserData user, CloudData? cloud, {bool keepPlaces = true}) {
  if (cloud == null) return user;
  final joined = withCloud(user, cloud);
  if (!keepPlaces) return joined;
  return joined.copyWith(places: {...joined.places, ...user.places}.toList());
}

CloudData cloudChanges(CloudData before, CloudData after) => {
  for (final part in const ['places', 'units'])
    if (_changes(_map(before, part), _map(after, part)) case final changes
        when changes.isNotEmpty)
      part: changes,
};

Map<String, Object?> _changes(
  Map<String, Object?> before,
  Map<String, Object?> after,
) => {
  for (final key in before.keys)
    if (!after.containsKey(key)) key: null,
  for (final MapEntry(:key, :value) in after.entries)
    if (_text(before[key]) != _text(value)) key: value,
};

String _text(Object? value) => jsonEncode(
  value is Map
      ? [
          for (final key in value.keys.cast<String>().toList()..sort())
            [
              key,
              value[key] is num ? (value[key] as num).toDouble() : value[key],
            ],
        ]
      : value,
);

Map<String, Object?> _map(CloudData cloud, String key) => switch (cloud[key]) {
  final Map<Object?, Object?> value => value.cast<String, Object?>(),
  _ => const {},
};

List<Place> _places(CloudData cloud) {
  final found = <(num, Place)>[];
  for (final value in _map(cloud, 'places').values) {
    if (value case {
      'name': final String _,
      'lat': final num _,
      'lon': final num _,
    }) {
      final order = value['order'];
      found.add((
        order is num ? order : double.maxFinite,
        Place.fromJson(value.cast<String, dynamic>()),
      ));
    }
  }
  found.sort((a, b) {
    final byOrder = a.$1.compareTo(b.$1);
    return byOrder != 0 ? byOrder : a.$2.key.compareTo(b.$2.key);
  });
  return {for (final (_, place) in found) place}.toList();
}
