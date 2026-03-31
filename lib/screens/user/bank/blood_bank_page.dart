// lib/screens/user/banks/blood_banks_page.dart
import 'dart:math' show cos, sqrt, asin;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

class BloodBanksPage extends StatefulWidget {
  const BloodBanksPage({super.key});

  @override
  State<BloodBanksPage> createState() => _BloodBanksPageState();
}

class _BloodBanksPageState extends State<BloodBanksPage> {
  Position? _userPos;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _banks = [];

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 1) Try get user location (skip or fallback on web)
      if (!kIsWeb) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          // location not available; continue without it
          _userPos = null;
        } else {
          _userPos = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.best);
        }
      } else {
        // web: skip location (or implement web geolocation separately)
        _userPos = null;
      }

      // 2) Fetch all banks
      final snap =
          await FirebaseFirestore.instance.collection('blood_banks').get();

      final docs = snap.docs;

      // 3) Map docs → include computed distance if possible
      final List<Map<String, dynamic>> temp = docs.map((d) {
        final data = d.data() as Map<String, dynamic>;
        double? lat;
        double? lng;
        try {
          final dynamic latVal = data['latitude'];
          final dynamic lngVal = data['longitude'];
          if (latVal != null) {
            lat = (latVal is num)
                ? latVal.toDouble()
                : double.tryParse('$latVal');
          }
          if (lngVal != null) {
            lng = (lngVal is num)
                ? lngVal.toDouble()
                : double.tryParse('$lngVal');
          }
        } catch (_) {
          lat = null;
          lng = null;
        }

        double? distanceKm;
        if (_userPos != null && lat != null && lng != null) {
          distanceKm =
              _distanceInKm(_userPos!.latitude, _userPos!.longitude, lat, lng);
        }

        return {
          'id': d.id,
          'data': data,
          'lat': lat,
          'lng': lng,
          'distanceKm': distanceKm,
        };
      }).toList();

      // 4) Sort: if we have distances, sort by distance; otherwise by createdAt desc
      temp.sort((a, b) {
        final da = a['distanceKm'];
        final db = b['distanceKm'];
        if (da != null && db != null) {
          return (da as double).compareTo(db as double);
        } else if (da != null) {
          return -1;
        } else if (db != null) {
          return 1;
        } else {
          final DateTime ta = (a['data']['createdAt'] is Timestamp)
              ? (a['data']['createdAt'] as Timestamp).toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          final DateTime tb = (b['data']['createdAt'] is Timestamp)
              ? (b['data']['createdAt'] as Timestamp).toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          return tb.compareTo(ta); // newest first
        }
      });

      setState(() {
        _banks = temp;
      });
    } catch (e) {
      setState(() => _error = 'Error loading banks: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  // Haversine formula (approx) -> returns kilometers
  double _distanceInKm(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // pi / 180
    final a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * R * asin(...)
  }

  Future<void> _callNumber(BuildContext context, String? number) async {
    if (number == null || number.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Phone not available')));
      return;
    }
    final uri = Uri(scheme: 'tel', path: number.trim());
    try {
      if (!await launchUrl(uri)) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open dialer')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Call error: $e')));
    }
  }

  Future<void> _openMap(BuildContext context, double? lat, double? lng) async {
    if (lat == null || lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location not available')));
      return;
    }
    final Uri mapUrl = Uri.parse(
        "https://www.google.com/maps/search/?api=1&query=${lat.toString()},${lng.toString()}");
    try {
      if (!await launchUrl(mapUrl, mode: LaunchMode.externalApplication)) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not open maps')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Map error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blood Banks'),
        backgroundColor: Colors.redAccent,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.red))
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _initData,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _banks.length,
                    itemBuilder: (context, i) {
                      final item = _banks[i];
                      final data = item['data'] as Map<String, dynamic>;
                      final double? distanceKm = item['distanceKm'] as double?;
                      final lat = item['lat'] as double?;
                      final lng = item['lng'] as double?;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      data['name'] ?? 'Unknown',
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.redAccent),
                                    ),
                                  ),
                                  if (distanceKm != null)
                                    Text(
                                      "${distanceKm.toStringAsFixed(1)} km",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if ((data['address'] ?? '').toString().isNotEmpty)
                                Text(data['address'] ?? '',
                                    style: const TextStyle(fontSize: 14)),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  if ((data['phone'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Icon(Icons.phone,
                                        size: 16, color: Colors.grey),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(data['phone'] ?? '',
                                        style: const TextStyle(fontSize: 14)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _callNumber(
                                          context, data['phone'] as String?),
                                      icon: const Icon(Icons.call),
                                      label: const Text('Call'),
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.redAccent),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _openMap(context, lat, lng),
                                      icon: const Icon(Icons.map),
                                      label: const Text('Navigate'),
                                      style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                              color: Colors.redAccent)),
                                    ),
                                  ),
                                ],
                              )
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
