// lib/screens/admin/requests/admin_requests_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class AdminRequestsPage extends StatefulWidget {
  const AdminRequestsPage({super.key});

  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  final _requestsRef = FirebaseFirestore.instance.collection('requests');
  final _usersRef = FirebaseFirestore.instance.collection('users');

  // Try several paths for nested lookups.
  String _firstString(Map<String, dynamic> data, List<List<String>> paths,
      [String fallback = '']) {
    for (final path in paths) {
      dynamic cur = data;
      bool ok = true;
      for (final part in path) {
        if (cur is Map<String, dynamic> && cur.containsKey(part)) {
          cur = cur[part];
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

  String _friendlyCity(String? raw) {
    if (raw == null) return 'Not specified';
    final s = raw.trim();
    if (s.isEmpty) return 'Not specified';
    if (s.toLowerCase() == 'webuser') return 'Not specified';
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
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        throw 'Cannot open dialer';
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not call: $e')));
    }
  }

  Future<void> _updateStatus(
      BuildContext context, String docId, String newStatus) async {
    final admin = FirebaseAuth.instance.currentUser;
    try {
      await _requestsRef.doc(docId).update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
        'handledBy': admin?.uid ?? '',
      });
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Request marked $newStatus')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to update: $e')));
    }
  }

  Future<void> _rejectWithReason(BuildContext context, String docId) async {
    final TextEditingController noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject request'),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Reject')),
        ],
      ),
    );

    if (ok == true) {
      try {
        await _requestsRef.doc(docId).update({
          'status': 'Rejected',
          'updatedAt': FieldValue.serverTimestamp(),
          'note': noteCtrl.text.trim(),
          'handledBy': FirebaseAuth.instance.currentUser?.uid ?? '',
        });
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Request rejected')));
      } catch (e) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Failed to reject: $e')));
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved':
        return Colors.green;
      case 'Completed':
        return Colors.blue;
      case 'Rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  Widget _requestCardContent({
    required String docId,
    required String displayName,
    required String blood,
    required String hospital,
    required String city,
    required String address,
    required String phone,
    required String reason,
    required String status,
    required Map<String, dynamic> rawRequest,
    Map<String, dynamic>? rawUser,
  }) {
    return Column(
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    "$displayName · $blood",
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: _statusColor(status).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text(status,
                      style: TextStyle(
                          color: _statusColor(status),
                          fontWeight: FontWeight.w600)),
                ),
              ]),
              const SizedBox(height: 8),
              Text("Hospital: ${hospital.isEmpty ? '-' : hospital}"),
              Text("City: ${city.isEmpty ? 'Not specified' : city}"),
              // NEW: explicit Address display (preferred)
              if (address.isNotEmpty) Text("Address: $address"),
              if (phone.isNotEmpty) Text("Phone: $phone"),
              if (reason.isNotEmpty) Text("Note: $reason"),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (status == 'Pending') ...[
                  ElevatedButton.icon(
                    onPressed: () => _updateStatus(context, docId, 'Approved'),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Approve'),
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _rejectWithReason(context, docId),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Reject'),
                  ),
                ] else if (status == 'Approved') ...[
                  ElevatedButton.icon(
                    onPressed: () => _updateStatus(context, docId, 'Completed'),
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Mark Completed'),
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _rejectWithReason(context, docId),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Reject'),
                  ),
                ] else ...[
                  TextButton(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete request?'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel')),
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete',
                                    style: TextStyle(color: Colors.red))),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        try {
                          await _requestsRef.doc(docId).delete();
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Request deleted')));
                        } catch (e) {
                          if (mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Delete failed: $e')));
                        }
                      }
                    },
                    child: const Text('Delete',
                        style: TextStyle(color: Colors.red)),
                  )
                ]
              ]),
              const SizedBox(height: 6),
              // Call button (prefers contactNumber) placed at card bottom-right if phone exists
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Call',
                    onPressed: phone.isNotEmpty ? () => _call(phone) : null,
                    icon: Icon(Icons.call,
                        color:
                            phone.isNotEmpty ? Colors.redAccent : Colors.grey),
                  ),
                ],
              ),
            ]),
          ),
        ),
        // Debug panel if phone or city missing, to help you inspect keys
        if (phone.isEmpty || city == 'Not specified')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: ExpansionTile(
              title: const Text('Debug: raw document keys (tap to inspect)'),
              children: [
                const Text('Request doc (top-level):',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ...rawRequest.entries.map((e) => Text('${e.key}: ${e.value}')),
                if (rawUser != null) ...[
                  const SizedBox(height: 8),
                  const Text('User doc (fallback):',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  ...rawUser.entries.map((e) => Text('${e.key}: ${e.value}')),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRequestCard(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    // candidate key paths
    final namePaths = [
      ['patientName'],
      ['requesterName'],
      ['name'],
      ['requester', 'name'],
      ['user', 'name'],
    ];
    final bloodPaths = [
      ['bloodGroup'],
      ['blood'],
      ['requestedBlood'],
    ];
    final hospitalPaths = [
      ['hospitalName'],
      ['hospital'],
      ['facility'],
    ];
    final cityPaths = [
      ['city'],
      ['userCity'],
      ['location'],
      ['address', 'city'],
      ['address'],
    ];
    // phonePaths with contactNumber first (we prefer contactNumber)
    final phonePaths = [
      ['contactNumber'],
      ['contactPhone'],
      ['contact', 'number'],
      ['contact', 'phone'],
      ['phone'],
      ['phoneNumber'],
      ['mobile'],
      ['mobileNumber'],
      ['user', 'phone'],
    ];
    final addressPaths = [
      ['address'],
      ['fullAddress'],
      ['location'],
      ['address', 'full'],
      ['address', 'line1'],
    ];
    final reasonPaths = [
      ['reason'],
      ['note'],
      ['message'],
    ];
    final statusPaths = [
      ['status'],
    ];
    final uidKeys = ['userId', 'uid', 'createdBy', 'requesterId', 'user'];

    final reqName = _firstString(data, namePaths, '');
    final reqBlood = _firstString(data, bloodPaths, '-');
    final reqHospital = _firstString(data, hospitalPaths, '');
    final reqCityRaw = _firstString(data, cityPaths, '');
    final reqPhone = _firstString(data, phonePaths, '');
    final reqAddress = _firstString(data, addressPaths, '');
    final reqReason = _firstString(data, reasonPaths, '');
    final reqStatus = _firstString(data, statusPaths, 'Pending');

    // find user id (top-level or nested)
    String reqUserId = '';
    for (final k in uidKeys) {
      final v = data[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        reqUserId = v.toString().trim();
        break;
      }
    }
    if (reqUserId.isEmpty) {
      final nested = _firstString(
          data,
          [
            ['requester', 'uid'],
            ['requester', 'userId'],
            ['user', 'uid'],
          ],
          '');
      if (nested.isNotEmpty) reqUserId = nested;
    }

    // If we have a user id, fetch the user doc for fallbacks
    if (reqUserId.isNotEmpty) {
      return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _usersRef.doc(reqUserId).get(),
        builder: (context, userSnap) {
          final userData = (userSnap.hasData && userSnap.data!.exists)
              ? (userSnap.data!.data() ?? <String, dynamic>{})
              : <String, dynamic>{};

          final displayName = reqName.isNotEmpty
              ? reqName
              : _firstString(
                  userData,
                  [
                    ['name'],
                    ['fullName'],
                    ['displayName']
                  ],
                  'Unknown');

          // prefer contactNumber then other phone keys
          final displayPhone = reqPhone.isNotEmpty
              ? reqPhone
              : _firstString(
                  userData,
                  [
                    ['contactNumber'],
                    ['phone'],
                    ['phoneNumber'],
                    ['mobile'],
                  ],
                  '');

          // prefer explicit address (request-level -> request-level addressPaths -> user.address)
          final addressCandidate = reqAddress.isNotEmpty
              ? reqAddress
              : _firstString(userData, addressPaths, '');

          final cityCandidate =
              (reqCityRaw.isNotEmpty && reqCityRaw.toLowerCase() != 'webuser')
                  ? reqCityRaw
                  : _firstString(
                      userData,
                      [
                        ['city'],
                        ['location'],
                        ['address', 'city']
                      ],
                      '');

          final displayCity = _friendlyCity(cityCandidate);
          final displayHospital = reqHospital.isNotEmpty
              ? reqHospital
              : _firstString(
                  userData,
                  [
                    ['hospitalName'],
                    ['hospital']
                  ],
                  '');
          final displayBlood = reqBlood != '-'
              ? reqBlood
              : _firstString(
                  userData,
                  [
                    ['bloodGroup'],
                    ['blood']
                  ],
                  '-');

          return _requestCardContent(
            docId: doc.id,
            displayName: displayName,
            blood: displayBlood,
            hospital: displayHospital,
            city: displayCity,
            address: addressCandidate,
            phone: displayPhone,
            reason: reqReason,
            status: reqStatus,
            rawRequest: data,
            rawUser: userData,
          );
        },
      );
    }

    // No userId — use request-level values directly
    final displayCity = _friendlyCity(reqCityRaw);
    final displayName = reqName.isNotEmpty ? reqName : 'Unknown';

    return _requestCardContent(
      docId: doc.id,
      displayName: displayName,
      blood: reqBlood,
      hospital: reqHospital,
      city: displayCity,
      address: reqAddress,
      phone: reqPhone,
      reason: reqReason,
      status: reqStatus,
      rawRequest: data,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Blood Requests'),
          backgroundColor: Colors.redAccent),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _requestsRef.orderBy('createdAt', descending: true).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          if (snap.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty)
            return const Center(child: Text('No requests found'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, i) => _buildRequestCard(docs[i]),
          );
        },
      ),
    );
  }
}
