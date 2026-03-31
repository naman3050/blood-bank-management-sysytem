// lib/screens/admin/donors/admin_donors_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class AdminDonorsPage extends StatefulWidget {
  const AdminDonorsPage({super.key});

  @override
  State<AdminDonorsPage> createState() => _AdminDonorsPageState();
}

class _AdminDonorsPageState extends State<AdminDonorsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String _search = '';
  String? _cityFilter;
  String? _bloodGroupFilter;
  bool _showAllUsers = true;

  final List<String> _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-'
  ];

  // Try multiple paths to find a string value
  String _firstString(Map<String, dynamic> data, List<List<String>> paths,
      [String fallback = '']) {
    for (final path in paths) {
      dynamic cur = data;
      bool ok = true;
      for (final p in path) {
        if (cur is Map<String, dynamic> && cur.containsKey(p)) {
          cur = cur[p];
        } else {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      if (cur == null) continue;
      final s = cur.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return fallback;
  }

  String _friendlyCity(String raw) {
    final s = raw.trim();
    if (s.isEmpty || s.toLowerCase() == 'webuser') return 'Not specified';
    return s;
  }

  Future<void> _call(String phone) async {
    final p = phone.trim();
    if (p.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Phone not available')));
      return;
    }
    final uri = Uri(scheme: 'tel', path: p);
    try {
      if (await canLaunchUrl(uri))
        await launchUrl(uri);
      else
        throw 'Cannot open dialer';
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not call: $e')));
    }
  }

  Future<void> _sms(String phone) async {
    final p = phone.trim();
    if (p.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Phone not available')));
      return;
    }
    final uri = Uri(scheme: 'sms', path: p);
    try {
      if (await canLaunchUrl(uri))
        await launchUrl(uri);
      else
        throw 'Cannot open SMS app';
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not open SMS app: $e')));
    }
  }

  Future<void> _toggleAvailability(String uid, bool current) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .set({'isAvailable': !current}, SetOptions(merge: true));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(!current ? 'Marked available' : 'Marked unavailable')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _toggleDonor(String uid, bool current) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .set({'isDonor': !current}, SetOptions(merge: true));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                !current ? 'User marked as donor' : 'User removed as donor')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _deleteUser(String uid) async {
    final adminUid = _auth.currentUser?.uid;
    if (adminUid == uid) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot delete yourself')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete user'),
        content: const Text(
            'Are you sure you want to delete this user document? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _firestore.collection('users').doc(uid).delete();
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('User deleted')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  // Keep simple orderBy to avoid composite index requirement.
  Query<Map<String, dynamic>> _buildQuery() {
    return _firestore
        .collection('users')
        .orderBy('createdAt', descending: true);
  }

  Widget _buildTopFilters() {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(12),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search name, city, blood group or phone',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                ),
                onChanged: (v) =>
                    setState(() => _search = v.trim().toLowerCase()),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
              onPressed: () => setState(() {
                    _cityFilter = null;
                    _bloodGroupFilter = null;
                    _search = '';
                  }),
              icon: const Icon(Icons.clear)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                  labelText: 'City (filter)',
                  prefixIcon: Icon(Icons.location_city),
                  border: OutlineInputBorder(),
                  isDense: true),
              onChanged: (v) => setState(
                  () => _cityFilter = v.trim().isEmpty ? null : v.trim()),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 140,
            child: DropdownButtonFormField<String?>(
              value: _bloodGroupFilter,
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Any')),
                ..._bloodGroups
                    .map((g) =>
                        DropdownMenuItem<String?>(value: g, child: Text(g)))
                    .toList(),
              ],
              onChanged: (val) => setState(() => _bloodGroupFilter = val),
              decoration: const InputDecoration(
                  labelText: 'Blood Group',
                  border: OutlineInputBorder(),
                  isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          Column(children: [
            const Text('Show all users', style: TextStyle(fontSize: 12)),
            Switch(
                value: _showAllUsers,
                onChanged: (v) => setState(() => _showAllUsers = v))
          ]),
        ]),
      ]),
    );
  }

  // Builds card showing name, city, phone explicitly and uses displayPhone for call/sms
  Widget _buildCardFromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();

    // Prefer common keys in priority order
    final displayName = _firstString(
        data,
        [
          ['name'],
          ['fullName'],
          ['displayName'],
          ['profile', 'name'],
        ],
        'Unknown');

    final displayPhone = _firstString(
        data,
        [
          ['contactNumber'],
          ['phone'],
          ['mobile'],
          ['phoneNumber'],
          ['contact'],
          ['profile', 'phone'],
        ],
        '');

    final displayCityRaw = _firstString(
        data,
        [
          ['city'],
          ['location'],
          ['address'],
          ['profile', 'city'],
        ],
        '');
    final displayCity = displayCityRaw.isEmpty
        ? 'Not specified'
        : _friendlyCity(displayCityRaw);

    final displayBlood = _firstString(
        data,
        [
          ['bloodGroup'],
          ['blood'],
          ['blood_group'],
          ['profile', 'bloodGroup'],
        ],
        '-');

    final donationCount = (data['donationCount'] ?? 0).toString();
    final isAvailable = data['isAvailable'] == true;
    final isDonor = data['isDonor'] == true;

    // client-side filters
    if (!_showAllUsers && !isDonor) return const SizedBox.shrink();
    final s = _search;
    if (s.isNotEmpty) {
      final matches = displayName.toLowerCase().contains(s) ||
          displayCity.toLowerCase().contains(s) ||
          displayBlood.toLowerCase().contains(s) ||
          displayPhone.toLowerCase().contains(s);
      if (!matches) return const SizedBox.shrink();
    }
    if (_cityFilter != null && _cityFilter!.isNotEmpty) {
      if (!displayCity.toLowerCase().contains(_cityFilter!.toLowerCase()))
        return const SizedBox.shrink();
    }
    if (_bloodGroupFilter != null && _bloodGroupFilter!.isNotEmpty) {
      if (displayBlood.toLowerCase() != _bloodGroupFilter!.toLowerCase())
        return const SizedBox.shrink();
    }

    return Column(children: [
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            CircleAvatar(
                radius: 28,
                backgroundColor: Colors.redAccent.withOpacity(0.12),
                child: Text(displayBlood,
                    style: const TextStyle(
                        color: Colors.redAccent, fontWeight: FontWeight.bold))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(displayName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16))),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: isAvailable
                                ? Colors.green.shade100
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(isAvailable ? 'Available' : 'Unavailable',
                            style: TextStyle(
                                color: isAvailable
                                    ? Colors.green.shade800
                                    : Colors.grey.shade700)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    // Explicit separate lines for City and Phone
                    Row(children: [
                      const Icon(Icons.location_city,
                          size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Text('City: $displayCity',
                              style: TextStyle(color: Colors.grey.shade700))),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      const Icon(Icons.phone, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Text(
                              displayPhone.isNotEmpty
                                  ? 'Phone: $displayPhone'
                                  : 'Phone: Not provided',
                              style: TextStyle(color: Colors.grey.shade700))),
                    ]),
                    const SizedBox(height: 6),
                    Text('Donations: $donationCount',
                        style: TextStyle(color: Colors.grey.shade700)),
                  ]),
            ),
            const SizedBox(width: 8),
            Column(children: [
              IconButton(
                  tooltip: 'Call',
                  onPressed: displayPhone.isNotEmpty
                      ? () => _call(displayPhone)
                      : null,
                  icon: Icon(Icons.call,
                      color: displayPhone.isNotEmpty
                          ? Colors.redAccent
                          : Colors.grey)),
              IconButton(
                  tooltip: 'SMS',
                  onPressed:
                      displayPhone.isNotEmpty ? () => _sms(displayPhone) : null,
                  icon: Icon(Icons.message,
                      color: displayPhone.isNotEmpty
                          ? Colors.blueAccent
                          : Colors.grey)),
              const SizedBox(height: 6),
              ElevatedButton(
                  onPressed: () => _toggleDonor(doc.id, isDonor),
                  style: ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color.fromARGB(255, 244, 242, 245)),
                  child: Text(isDonor ? 'Unmark' : 'Make donor')),
              const SizedBox(height: 6),
              OutlinedButton(
                  onPressed: () => _toggleAvailability(doc.id, isAvailable),
                  child: Text(
                      isAvailable ? 'Mark Unavailable' : 'Mark Available')),
            ]),
          ]),
        ),
      ),

      // Helpful debug expansion if phone or city missing
      if (displayPhone.isEmpty || displayCity == 'Not specified')
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: ExpansionTile(
            title: const Text('Debug: raw document (tap to inspect)'),
            children: [
              const SizedBox(height: 6),
              const Text('Request doc keys:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              ...data.entries.map((e) => Text('${e.key}: ${e.value}')),
            ],
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final query = _buildQuery();

    return Scaffold(
      appBar: AppBar(
          title: const Text('Donors'),
          backgroundColor: Colors.redAccent,
          elevation: 1),
      body: Column(children: [
        _buildTopFilters(),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: query.snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting)
                return const Center(
                    child: CircularProgressIndicator(color: Colors.redAccent));
              if (snap.hasError)
                return Center(child: Text('Error: ${snap.error}'));
              final docs = snap.data?.docs ?? [];
              if (docs.isEmpty)
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('No donors found',
                              style: TextStyle(fontSize: 16)),
                          const SizedBox(height: 12),
                          ElevatedButton(
                              onPressed: () =>
                                  setState(() => _showAllUsers = true),
                              child: const Text('Show all users'))
                        ])));
              return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _buildCardFromDoc(docs[i]));
            },
          ),
        ),
      ]),
    );
  }
}
