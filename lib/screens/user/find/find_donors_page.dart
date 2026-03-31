// lib/screens/user/find/find_donors_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class FindDonorsPage extends StatefulWidget {
  const FindDonorsPage({super.key});

  @override
  State<FindDonorsPage> createState() => _FindDonorsPageState();
}

class _FindDonorsPageState extends State<FindDonorsPage> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _onlySameCity = true; // show local donors by default

  String? _userCity;
  String? _currentUid;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    _currentUid = user?.uid;
    if (user != null) {
      FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .then((doc) {
        final data = doc.data();
        if (data != null && mounted) {
          setState(() => _userCity = (data['city'] ?? '').toString());
        }
      });
    }
  }

  // helper to try multiple common phone/city/blood keys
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

  // -------------------------
  // Phone call helper (safe)
  // -------------------------
  Future<void> _call(String? phone) async {
    final phoneStr = (phone ?? '').toString().trim();
    if (phoneStr.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Phone not available')));
      }
      return;
    }

    final uri = Uri(scheme: 'tel', path: phoneStr);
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
  // SMS helper
  // -------------------------
  Future<void> _sms(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Phone not available')));
      return;
    }
    final uri = Uri(scheme: 'sms', path: phone.trim());
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        throw 'Cannot open SMS app';
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not open SMS: $e')));
    }
  }

  // -------------------------
  // In-app message: save to Firestore 'chats' collection
  // -------------------------
  Future<void> _sendInAppMessage(String donorUid, String donorName) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Login required')));
      return;
    }

    final textController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Message to $donorName'),
        content: TextField(
          controller: textController,
          maxLines: 4,
          decoration:
              const InputDecoration(hintText: 'Write a short message...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final text = textController.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx);

              final u1 = user.uid;
              final u2 = donorUid;
              final convId = (u1.compareTo(u2) < 0) ? '$u1\_$u2' : '$u2\_$u1';

              final chatRef =
                  FirebaseFirestore.instance.collection('chats').doc(convId);
              final messageRef = chatRef.collection('messages').doc();

              // ensure chat meta exists
              await chatRef.set({
                'participants': [u1, u2],
                'lastUpdated': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));

              // add message
              await messageRef.set({
                'senderId': u1,
                'receiverId': u2,
                'text': text,
                'createdAt': FieldValue.serverTimestamp(),
              });

              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message sent')));
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  // -------------------------
  // Query builder
  // -------------------------
  Query<Map<String, dynamic>> _buildQuery() {
    Query<Map<String, dynamic>> q =
        FirebaseFirestore.instance.collection('users').withConverter(
              fromFirestore: (snap, _) => snap.data() ?? <String, dynamic>{},
              toFirestore: (map, _) => map,
            );

    // only donors who are currently available
    q = q
        .where('isDonor', isEqualTo: true)
        .where('isAvailable', isEqualTo: true);

    // if prefer same city and we know user's city
    if (_onlySameCity && _userCity != null && _userCity!.isNotEmpty) {
      q = q.where('city', isEqualTo: _userCity);
    }

    // search is handled client-side
    return q;
  }

  // -------------------------
  // UI
  // -------------------------
  @override
  Widget build(BuildContext context) {
    final query = _buildQuery();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Donors'),
        backgroundColor: Colors.redAccent,
      ),
      body: Column(
        children: [
          // search + toggle
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(12),
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search name / blood group',
                        border: InputBorder.none,
                        contentPadding:
                            EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                      ),
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  children: [
                    const Text('Local'),
                    Switch(
                      value: _onlySameCity,
                      onChanged: (v) => setState(() => _onlySameCity = v),
                      activeColor: Colors.redAccent,
                    ),
                  ],
                )
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: query.snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child:
                          CircularProgressIndicator(color: Colors.redAccent));
                }
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Center(child: Text('No donors found'));
                }

                // client-side filtering for search and excluding current user
                final docs = snap.data!.docs.where((d) {
                  // exclude signed-in user
                  if (_currentUid != null && d.id == _currentUid) return false;

                  final data = d.data();
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final bg = (data['bloodGroup'] ?? data['blood'] ?? '')
                      .toString()
                      .toLowerCase();
                  if (_query.isEmpty) return true;
                  return name.contains(_query) || bg.contains(_query);
                }).toList();

                if (docs.isEmpty)
                  return const Center(
                      child: Text('No donors match your search'));

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final data = d.data();
                    final donorUid = d.id;

                    // flexible key lookups
                    final name = _firstString(
                        data,
                        [
                          ['name'],
                          ['fullName'],
                          ['displayName'],
                          ['profile', 'name'],
                        ],
                        'Unknown');

                    final bloodGroup = _firstString(
                        data,
                        [
                          ['bloodGroup'],
                          ['blood'],
                          ['blood_group'],
                          ['profile', 'bloodGroup'],
                        ],
                        '-');

                    final city = _firstString(
                        data,
                        [
                          ['city'],
                          ['location'],
                          ['address'],
                          ['profile', 'city'],
                        ],
                        '-');

                    final phone = _firstString(
                        data,
                        [
                          ['contactNumber'],
                          ['phone'],
                          ['mobile'],
                          ['phoneNumber'],
                          ['contact'],
                        ],
                        '');

                    final isAvailable = data['isAvailable'] == true;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor:
                                  Colors.redAccent.withOpacity(0.12),
                              child: Text(bloodGroup.toString(),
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
                                          child: Text(name.toString(),
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.bold))),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isAvailable
                                              ? Colors.green.shade100
                                              : Colors.grey.shade200,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                            isAvailable
                                                ? 'Available'
                                                : 'Unavailable',
                                            style: TextStyle(
                                                color: isAvailable
                                                    ? Colors.green.shade700
                                                    : Colors.grey.shade700)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(city.toString()),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              children: [
                                IconButton(
                                  onPressed: () => _call(phone),
                                  icon: const Icon(Icons.call,
                                      color: Colors.redAccent),
                                ),
                                IconButton(
                                  onPressed: () => _sms(phone),
                                  icon: const Icon(Icons.message,
                                      color: Colors.blueAccent),
                                ),
                                IconButton(
                                  onPressed: () => _sendInAppMessage(
                                      donorUid, name.toString()),
                                  icon: const Icon(Icons.chat_bubble_outline,
                                      color: Colors.grey),
                                ),
                              ],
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
