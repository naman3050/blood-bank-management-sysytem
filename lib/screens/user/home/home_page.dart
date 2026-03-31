// lib/screens/user/home/home_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// LOCATION packages
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

import '../find/find_donors_page.dart';
import '../bank/blood_bank_page.dart';
import '../requests/my_requests_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _userName = 'User';
  String? _userCity;
  bool _loadingUserInfo = true;
  bool _locationChecked = false;

  // when true we skip the city filter and show all recent requests
  bool _forceShowAllRequests = false;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _ensureLocation(); // attempt to get location & city
  }

  Future<void> _loadUserInfo() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data() ?? <String, dynamic>{};
          setState(() {
            _userName = (data['name'] ?? _userName).toString();
            _userCity = (data['city'] ?? '').toString();
            if (_userCity!.isEmpty) _userCity = null;
          });
        }
      }
    } catch (e) {
      // ignore errors; we'll show a generic view
    } finally {
      setState(() => _loadingUserInfo = false);
    }
  }

  // -------------------------
  // debug helper to show permission status
  // -------------------------
  Future<void> _debugShowPermissionStatus() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      final msg = 'Location service: $serviceEnabled\nPermission: $perm';
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Debug error: $e')));
    }
  }

  // -------------------------
  // LOCATION: request permission and reverse-geocode to city
  // -------------------------
  Future<void> _ensureLocation() async {
    if (_locationChecked) return;
    _locationChecked = true;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'Location services disabled. Enable to see nearby requests.')),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'Location permission denied. Enable to see nearby requests.')),
          );
        }
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'Location permission permanently denied. Open app settings to enable.'),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: () => Geolocator.openAppSettings(),
              ),
            ),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text('Location obtained: ${pos.latitude}, ${pos.longitude}')));
      }

      final placemarks =
          await placemarkFromCoordinates(pos.latitude, pos.longitude);

      if (placemarks.isNotEmpty && mounted) {
        final place = placemarks.first;
        final cityName = (place.locality ??
                place.subAdministrativeArea ??
                place.administrativeArea ??
                '')
            .trim();
        if (cityName.isNotEmpty) {
          final normalized = cityName;
          setState(() {
            _userCity = normalized;
            // when we get a city from location, we want to show nearby (reset forceShowAll)
            _forceShowAllRequests = false;
          });

          // update Firestore user doc with city only if missing or placeholder
          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            try {
              final ref =
                  FirebaseFirestore.instance.collection('users').doc(user.uid);
              final snap = await ref.get();
              final existing = (snap.data()?['city'] ?? '').toString().trim();
              if (existing.isEmpty || existing.toLowerCase() == 'webuser') {
                await ref.set({'city': normalized}, SetOptions(merge: true));
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('City saved to profile')));
              }
            } catch (e) {
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Save city failed: $e')));
            }
          }
        } else {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Could not resolve city from location')));
        }
      } else {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('No placemarks returned for current location')));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Location error: $e')));
    }
  }

  // Safe call helper (handles int or string phone stored in Firestore)
  Future<void> _callNumber(String? raw) async {
    final phone = (raw ?? '').toString().trim();
    if (phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone number not available')),
        );
      }
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        throw 'Cannot open dialer';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not call: $e')));
      }
    }
  }

  // -------------------------
  // Firestore requests query (safe: order by createdAt; filter by city when available)
  // -------------------------
  Query<Map<String, dynamic>> _requestsQuery() {
    final base =
        FirebaseFirestore.instance.collection('requests').withConverter(
              fromFirestore: (snap, _) => (snap.data() ?? <String, dynamic>{}),
              toFirestore: (map, _) => map,
            );

    Query<Map<String, dynamic>> q = base;

    // If we know user's city and not forcing show all, filter to show nearby requests
    if (!_forceShowAllRequests && _userCity != null && _userCity!.isNotEmpty) {
      q = q.where('city', isEqualTo: _userCity);
    }

    // order by createdAt if available (most recent first)
    try {
      q = q.orderBy('createdAt', descending: true);
    } catch (_) {
      // If createdAt missing on many docs, we'll fall back to the base query
      q = base;
    }

    return q;
  }

  String _formatTimestamp(dynamic ts) {
    try {
      if (ts == null) return '';
      DateTime dt;
      if (ts is Timestamp)
        dt = ts.toDate();
      else if (ts is int)
        dt = DateTime.fromMillisecondsSinceEpoch(ts);
      else if (ts is String)
        dt = DateTime.parse(ts);
      else
        return '';
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return '${diff.inSeconds}s ago';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _requestsQuery();

    return SafeArea(
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFEF5350), Color(0xFFE53935)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person, color: Colors.redAccent, size: 32),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Welcome,",
                          style:
                              TextStyle(color: Colors.white70, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(
                        _loadingUserInfo ? 'Loading...' : _userName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold),
                      )
                    ],
                  ),
                ),
                // debug location/permission button
                IconButton(
                  icon: const Icon(Icons.location_on, color: Colors.white),
                  onPressed: _debugShowPermissionStatus,
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon:
                      const Icon(Icons.notifications_none, color: Colors.white),
                  onPressed: () {},
                )
              ],
            ),
          ),

          // Quote / small banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              "Donate a pint, save a life — small act, big impact.",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),

          // 4 action buttons row (we show 3 active + Donate placeholder)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // DONATE placeholder: implement flow later
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Donate flow coming soon')));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 3,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Column(
                      children: const [
                        Icon(Icons.favorite, color: Colors.pink),
                        SizedBox(height: 6),
                        Text('Donate', style: TextStyle(color: Colors.black)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const FindDonorsPage())),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 3,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Column(
                      children: const [
                        Icon(Icons.search, color: Colors.redAccent),
                        SizedBox(height: 6),
                        Text('Find', style: TextStyle(color: Colors.black)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const BloodBanksPage())),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 3,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Column(
                      children: const [
                        Icon(Icons.local_hospital, color: Colors.redAccent),
                        SizedBox(height: 6),
                        Text('Banks', style: TextStyle(color: Colors.black)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const MyRequestsPage())),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      elevation: 3,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Column(
                      children: const [
                        Icon(Icons.receipt_long, color: Colors.redAccent),
                        SizedBox(height: 6),
                        Text('Requests', style: TextStyle(color: Colors.black)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Recent Requests header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text('Recent Requests',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_userCity != null)
                  Text(_userCity!, style: const TextStyle(color: Colors.grey)),
                if (_userCity == null)
                  TextButton(
                      onPressed: _ensureLocation,
                      child: const Text('Enable Location')),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Recent requests list (filtered by city if available and excluding Approved)
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: query.snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child:
                          CircularProgressIndicator(color: Colors.redAccent));
                }
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }

                final docs = snap.data?.docs ?? [];

                // If city-filtered query produced nothing and we have a user city,
                // show a quick action to view all recent requests instead.
                if (docs.isEmpty &&
                    _userCity != null &&
                    !_forceShowAllRequests) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('No nearby requests found',
                            style: TextStyle(fontSize: 16)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () =>
                              setState(() => _forceShowAllRequests = true),
                          child: const Text('Show all recent requests'),
                        ),
                      ]),
                    ),
                  );
                }

                if (docs.isEmpty) {
                  return const Center(child: Text('No recent requests found'));
                }

                // Render list but exclude approved requests client-side
                final visibleDocs = docs.where((doc) {
                  final d = doc.data();
                  final status =
                      (d['status'] ?? 'Pending').toString().toLowerCase();
                  return status != 'approved';
                }).toList();

                if (visibleDocs.isEmpty) {
                  return const Center(
                      child: Text('No recent (unapproved) requests found'));
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: visibleDocs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final d = visibleDocs[i].data();
                    final patient = (d['patientName'] ?? '').toString();
                    final bg = (d['bloodGroup'] ?? '').toString();
                    final city = (d['city'] ?? '').toString();
                    final contact =
                        (d['contactNumber'] ?? d['contact'] ?? '').toString();
                    final created = d['createdAt'];
                    final timeLabel = _formatTimestamp(created);

                    return Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor:
                                  Colors.redAccent.withOpacity(0.12),
                              child: Text(bg.isNotEmpty ? bg : '?',
                                  style: const TextStyle(
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                          child: Text(
                                              patient.isNotEmpty
                                                  ? patient
                                                  : 'Request',
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.bold))),
                                      Text(timeLabel,
                                          style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text('City: ${city.isNotEmpty ? city : '-'}',
                                      style: TextStyle(
                                          color: Colors.grey.shade700)),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () => _callNumber(contact),
                                        icon: const Icon(Icons.call, size: 18),
                                        label: const Text('Call'),
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.redAccent),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          final uri =
                                              Uri(scheme: 'sms', path: contact);
                                          launchUrl(uri);
                                        },
                                        icon: const Icon(Icons.message),
                                        label: const Text('Message'),
                                      )
                                    ],
                                  )
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
