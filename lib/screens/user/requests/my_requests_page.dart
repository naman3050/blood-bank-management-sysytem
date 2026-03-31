// lib/screens/user/requests/my_requests_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MyRequestsPage extends StatefulWidget {
  const MyRequestsPage({super.key});

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String _formatTimestamp(dynamic ts) {
    try {
      if (ts == null) return "";
      DateTime dt;
      if (ts is Timestamp) {
        dt = ts.toDate();
      } else if (ts is int) {
        dt = DateTime.fromMillisecondsSinceEpoch(ts);
      } else if (ts is String) {
        dt = DateTime.parse(ts);
      } else {
        return "";
      }
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inSeconds < 60) return "${diff.inSeconds}s ago";
      if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
      if (diff.inHours < 24) return "${diff.inHours}h ago";
      if (diff.inDays < 7) return "${diff.inDays}d ago";
      return "${dt.day}/${dt.month}/${dt.year}";
    } catch (_) {
      return "";
    }
  }

  Future<void> _cancelRequest(String docId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel request'),
        content: const Text('Are you sure you want to cancel this request?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes')),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await _firestore.collection('requests').doc(docId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request cancelled')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    // If not logged in show friendly UI (non-const so no const constructor error).
    if (user == null) {
      return Scaffold(
        appBar: AppBar(
            title: const Text('My Requests'),
            backgroundColor: Colors.redAccent),
        body: const Center(child: Text('Please log in to view your requests')),
      );
    }

    // DEBUG: print current uid. Compare this value with the `requestedBy` field in Firestore.
    // Check the debug console (run -> flutter run) and Firebase console.
    // ignore: avoid_print
    print('DEBUG: currentUser.uid = ${user.uid}');

    // Primary query: requests where requestedBy == user.uid
    final stream = _firestore
        .collection('requests')
        .where('requestedBy', isEqualTo: user.uid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Requests'),
        backgroundColor: Colors.redAccent,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {}); // rebuild / re-subscribe
            },
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.redAccent));
          }

          if (!snap.hasData || snap.data!.docs.isEmpty) {
            // Helpful troubleshooting UI: show current user uid and example doc check guidance
            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.info_outline, size: 48, color: Colors.grey),
                  const SizedBox(height: 12),
                  const Text("You have no requests yet.",
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Text(
                    "Debug hint: your UID is:\n${user.uid}",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Open Firestore → requests and check each document's `requestedBy` value. They must match this UID.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            );
          }

          // Convert docs to a list and sort by createdAt (newest first) if possible
          final docs = List<QueryDocumentSnapshot>.from(snap.data!.docs);
          docs.sort((a, b) {
            final aData = (a.data() as Map<String, dynamic>?) ?? {};
            final bData = (b.data() as Map<String, dynamic>?) ?? {};
            final aTs = aData['createdAt'];
            final bTs = bData['createdAt'];

            int aMillis = 0;
            int bMillis = 0;
            if (aTs is Timestamp)
              aMillis = aTs.millisecondsSinceEpoch;
            else if (aTs is int) aMillis = aTs;
            if (bTs is Timestamp)
              bMillis = bTs.millisecondsSinceEpoch;
            else if (bTs is int) bMillis = bTs;

            return bMillis.compareTo(aMillis);
          });

          // Debug print doc ids & requestedBy for verification
          // ignore: avoid_print
          print('DEBUG: my_requests docs: ${docs.map((d) => {
                "id": d.id,
                "requestedBy": (d.data() as Map?)?['requestedBy']
              }).toList()}');

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data =
                  (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};

              final patientName = (data['patientName'] ?? '').toString();
              final hospital = (data['hospitalName'] ?? '').toString();
              final bg = (data['bloodGroup'] ?? '').toString();
              final status = (data['status'] ?? 'Pending').toString();
              final created = data['createdAt'];
              final contact = (data['contactNumber'] ?? '').toString();

              final isPending = status.toLowerCase() == 'pending';

              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 3,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.redAccent.withOpacity(0.12),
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
                                    patientName.isNotEmpty
                                        ? patientName
                                        : 'Request',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                ),
                                Text(
                                  _formatTimestamp(created),
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hospital.isNotEmpty
                                  ? 'Hospital: $hospital'
                                  : 'Hospital: -',
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: status.toLowerCase() == 'pending'
                                        ? Colors.orange.shade100
                                        : status.toLowerCase() == 'approved'
                                            ? Colors.green.shade100
                                            : Colors.blueGrey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      color: status.toLowerCase() == 'pending'
                                          ? Colors.orange.shade800
                                          : status.toLowerCase() == 'approved'
                                              ? Colors.green.shade800
                                              : Colors.blueGrey.shade800,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                if (contact.isNotEmpty)
                                  Text('Contact: $contact',
                                      style: TextStyle(
                                          color: Colors.grey.shade700)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        children: [
                          if (isPending)
                            IconButton(
                              tooltip: 'Cancel request',
                              onPressed: () => _cancelRequest(doc.id),
                              icon: const Icon(Icons.cancel,
                                  color: Colors.redAccent),
                            ),
                          IconButton(
                            tooltip: 'Copy details',
                            onPressed: () {
                              final summary =
                                  'Patient: $patientName\nBlood Group: $bg\nHospital: $hospital\nContact: $contact\nStatus: $status';
                              Clipboard.setData(ClipboardData(text: summary));
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Copied')));
                            },
                            icon: const Icon(Icons.copy, color: Colors.grey),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
