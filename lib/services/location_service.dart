import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class LocationService {
  static Future<String?> getUserCity() async {
    try {
      // 🧭 On Web — skip GPS to prevent null crash
      if (kIsWeb) {
        print("🌐 Running on Web → skipping location lookup");
        return "WebUser";
      }

      // 🧭 On mobile — use geolocator & geocoding
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return "Unknown";

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return "Permission Denied";
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return "Permission Denied";
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        return placemarks.first.locality ?? "Unknown";
      }
      return "Unknown";
    } catch (e) {
      print("⚠️ Error getting city: $e");
      return "Unknown";
    }
  }
}
