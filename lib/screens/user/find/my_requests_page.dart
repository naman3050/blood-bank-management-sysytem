import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MyRequestsPage extends StatefulWidget {
  const MyRequestsPage({super.key});

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  final _user = FirebaseAuth.instance.currentUser;
  // store last known statuses to detect changes
  final Map<String, String> _lastStatuses = {};

  String _formatTimestamp(Timestamp? ts) {
    if (ts == null) return '-';
    return DateFormat('dd MMM yyyy, hh:mm a').format(ts.toDate());
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(
        body:
            Center(child: Text("You must be logged in to view your requests.")),
      );
    }

    final stream = FirebaseFirestore.instance
        .collection('requests')
        .where('requestedBy', isEqualTo: _user!.uid)
        .orderBy('createdAt', descending: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Requests'),
        backgroundColor: Colors.redAccent,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.redAccent));
          }
          if (!snap.hasData || snap.data!.docs.isEmpty) {
            return const Center(child: Text("You have no requests."));
          }

          final docs = snap.data!.docs;

          // detect status changes and show SnackBar
          WidgetsBinding.instance.addPostFrameCallback((_) {
            for (final d in docs) {
              final id = d.id;
              final data = d.data() as Map<String, dynamic>;
              final status = (data['status'] ?? '').toString();
              final prev = _lastStatuses[id];
              if (prev != null && prev != status) {
                // status changed
                final msg = status == 'Approved'
                    ? "Your request '${data['patientName'] ?? ''}' was APPROVED."
                    : status == 'Rejected'
                        ? "Your request '${data['patientName'] ?? ''}' was REJECTED."
                        : "Status updated: $status";
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(msg)),
                );
              }
              _lastStatuses[id] = status;
            }
          });

          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;

              final status = (data['status'] ?? 'Pending').toString();
              final statusColor = status == 'Pending'
                  ? Colors.orange
                  : status == 'Approved'
                      ? Colors.green
                      : status == 'Rejected'
                          ? Colors.red
                          : Colors.blue;

              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "${data['patientName'] ?? 'Patient'} • ${data['bloodGroup'] ?? ''}",
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: statusColor.withOpacity(0.3)),
                            ),
                            child: Text(status,
                                style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text("Hospital: ${data['hospitalName'] ?? '-'}"),
                      Text("City: ${data['city'] ?? '-'}"),
                      const SizedBox(height: 6),
                      Text("Contact: ${data['contactNumber'] ?? '-'}"),
                      const SizedBox(height: 6),
                      if ((data['reason'] ?? '').toString().isNotEmpty)
                        Text("Note: ${data['reason']}"),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                              "Requested: ${_formatTimestamp(data['createdAt'] as Timestamp?)}",
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 12)),
                          Text(
                            data['updatedAt'] != null
                                ? "Updated: ${_formatTimestamp(data['updatedAt'] as Timestamp?)}"
                                : "",
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 12),
                          )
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
