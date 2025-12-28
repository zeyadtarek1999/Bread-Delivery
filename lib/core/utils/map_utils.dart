import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Utility class for map-related operations
class MapUtils {
  /// Validates if coordinates are valid (not null island or invalid)
  static bool isValidCoordinate(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (lat == 0.0 && lng == 0.0) return false;
    if (lat < -90 || lat > 90) return false;
    if (lng < -180 || lng > 180) return false;
    return true;
  }

  /// Validates LatLng object
  static bool isValidLatLng(LatLng? position) {
    if (position == null) return false;
    return isValidCoordinate(position.latitude, position.longitude);
  }

  /// Creates a safe LatLng, returns null if invalid
  static LatLng? safeLatLng(double? lat, double? lng) {
    if (!isValidCoordinate(lat, lng)) return null;
    return LatLng(lat!, lng!);
  }

  /// Calculates bounds from a list of points
  static LatLngBounds? boundsFromPoints(List<LatLng> points) {
    if (points.isEmpty) return null;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      if (!isValidLatLng(point)) continue;
      minLat = minLat < point.latitude ? minLat : point.latitude;
      maxLat = maxLat > point.latitude ? maxLat : point.latitude;
      minLng = minLng < point.longitude ? minLng : point.longitude;
      maxLng = maxLng > point.longitude ? maxLng : point.longitude;
    }

    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }

  /// Creates a camera position with safe defaults
  static CameraPosition safeCameraPosition({
    required double lat,
    required double lng,
    double zoom = 14.0,
  }) {
    // Default to a known location if coordinates are invalid
    if (!isValidCoordinate(lat, lng)) {
      // Default to Cairo, Egypt as fallback
      return const CameraPosition(
        target: LatLng(30.0444, 31.2357),
        zoom: 12.0,
      );
    }

    return CameraPosition(
      target: LatLng(lat, lng),
      zoom: zoom,
    );
  }

  /// Parses string coordinates safely
  static double? parseCoordinate(String? value) {
    if (value == null || value.isEmpty) return null;
    return double.tryParse(value.trim());
  }
}

