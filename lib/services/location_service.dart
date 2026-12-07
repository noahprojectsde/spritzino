import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class PlaceFix {
  final double lat;
  final double lon;
  final String? name;
  const PlaceFix(this.lat, this.lon, this.name);
}

/// Optionaler Ort pro Spritz. Orte werden nur lokal gespeichert und nie
/// hochgeladen.
class LocationService {
  final _geocoding = Geocoding();

  /// Fragt die Berechtigung an. true = darf Standort nutzen.
  Future<bool> requestPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  Future<PlaceFix?> current() async {
    try {
      final p = await Geolocator.checkPermission();
      if (p != LocationPermission.always && p != LocationPermission.whileInUse) {
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      String? name;
      try {
        final marks =
            await _geocoding.placemarkFromCoordinates(pos.latitude, pos.longitude);
        if (marks.isNotEmpty) name = _describe(marks.first);
      } catch (_) {}
      return PlaceFix(pos.latitude, pos.longitude, name);
    } catch (_) {
      return null;
    }
  }

  String? _describe(Placemark m) {
    final parts = <String>[];
    final street = m.street?.trim() ?? '';
    final sub = m.subLocality?.trim() ?? '';
    final city = m.locality?.trim() ?? '';
    if (sub.isNotEmpty) {
      parts.add(sub);
    } else if (street.isNotEmpty) {
      parts.add(street);
    }
    if (city.isNotEmpty && !parts.contains(city)) parts.add(city);
    return parts.isEmpty ? null : parts.join(', ');
  }
}
