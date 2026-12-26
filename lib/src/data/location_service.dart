import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LocationProblem { denied, blocked, off, unavailable }

class LocationFailure implements Exception {
  const LocationFailure(this.problem);
  final LocationProblem problem;
}

class LocationService {
  const LocationService(this._prefs);

  static const _declinedKey = 'google_location_declined';
  final SharedPreferences _prefs;

  Future<(double, double)> locate({bool ask = true}) async {
    if (!kIsWeb) await _ensureAllowed(ask);
    if (!kIsWeb && (_prefs.getBool(_declinedKey) ?? false)) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return _round(last);
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
        ),
      ).timeout(const Duration(seconds: 15));
      return _round(position);
    } on PermissionDeniedException {
      throw const LocationFailure(LocationProblem.denied);
    } catch (error) {
      if (error is LocationServiceDisabledException) {
        await _prefs.setBool(_declinedKey, true);
      }
      final last = kIsWeb ? null : await Geolocator.getLastKnownPosition();
      if (last != null) return _round(last);
      if (kIsWeb &&
          await Geolocator.checkPermission() ==
              LocationPermission.deniedForever) {
        throw const LocationFailure(LocationProblem.denied);
      }
      throw const LocationFailure(LocationProblem.unavailable);
    }
  }

  Future<void> _ensureAllowed(bool ask) async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationFailure(LocationProblem.denied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(LocationProblem.blocked);
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure(LocationProblem.off);
    }
  }

  (double, double) _round(Position position) => (
    (position.latitude * 100).round() / 100,
    (position.longitude * 100).round() / 100,
  );

  Future<void> openSettings(LocationProblem problem) async {
    if (problem == LocationProblem.off) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
