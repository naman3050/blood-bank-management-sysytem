// lib/screens/user/request_blood_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RequestBloodPage extends StatefulWidget {
  const RequestBloodPage({super.key});

  @override
  State<RequestBloodPage> createState() => _RequestBloodPageState();
}

class _RequestBloodPageState extends State<RequestBloodPage> {
  final _formKey = GlobalKey<FormState>();

  final _patient = TextEditingController();
  final _hospital = TextEditingController();
  final _contact = TextEditingController();
  final _reason = TextEditingController();
  final _address = TextEditingController(); // NEW: address / city field

  String? _selectedGroup;
  bool _loading = false;

  final List<String> _groups = [
    "A+",
    "A-",
    "B+",
    "B-",
    "AB+",
    "AB-",
    "O+",
    "O-"
  ];

  @override
  void initState() {
    super.initState();
    _prefillFromProfile();
  }

  Future<void> _prefillFromProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();
      final data = userDoc.data() ?? {};
      // Prefill phone and city/address if available
      final phone = (data['phone'] ?? data['contactNumber'] ?? '').toString();
      final city = (data['city'] ?? data['location'] ?? data['address'] ?? '')
          .toString();
      if (phone.isNotEmpty && _contact.text.isEmpty) _contact.text = phone;
      if (city.isNotEmpty && _address.text.isEmpty) _address.text = city;
    } catch (_) {
      // ignore prefill errors silently
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Login required")),
        );
        setState(() => _loading = false);
        return;
      }

      // Fetch user profile to get name / city fallback
      final userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();

      final data = userDoc.data() ?? {};

      // Resolve city: prefer address input, else profile city, else empty
      final cityValue = _address.text.trim().isNotEmpty
          ? _address.text.trim()
          : (data["city"] ?? data["location"] ?? "").toString();

      // Store request with consistent keys (admin UI expects many of these)
      await FirebaseFirestore.instance.collection("requests").add({
        "patientName": _patient.text.trim(),
        // store both keys for compatibility
        "hospital": _hospital.text.trim(),
        "hospitalName": _hospital.text.trim(),
        // contact fields (admin code checks contactNumber/contactPhone/phone)
        "contact": _contact.text.trim(),
        "contactNumber": _contact.text.trim(),
        // address/city fields
        "address": _address.text.trim(),
        "city": cityValue,
        // blood group
        "bloodGroup": _selectedGroup,
        // requester references (many admin variants)
        "requestedBy": user.uid,
        "userId": user.uid,
        "requestedByName": data["name"] ?? "",
        "requesterName": data["name"] ?? "",
        // reason/note
        "reason": _reason.text.trim(),
        "note": _reason.text.trim(),
        "status": "Pending",
        "createdAt": FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Blood request submitted successfully"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _patient.dispose();
    _hospital.dispose();
    _contact.dispose();
    _reason.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Request Blood"),
        backgroundColor: Colors.redAccent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _input(_patient, "Patient Name", Icons.person),
              _input(_hospital, "Hospital Name", Icons.local_hospital),
              _input(_contact, "Contact Number", Icons.phone,
                  keyboard: TextInputType.phone),
              // NEW: Address / City input
              Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: TextFormField(
                  controller: _address,
                  keyboardType: TextInputType.streetAddress,
                  decoration: InputDecoration(
                    labelText: "Address / City",
                    prefixIcon: const Icon(Icons.location_city,
                        color: Colors.redAccent),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) => v == null || v.isEmpty ? "Required" : null,
                ),
              ),
              DropdownButtonFormField<String>(
                value: _selectedGroup,
                decoration: const InputDecoration(
                  labelText: "Blood Group",
                  prefixIcon: Icon(Icons.bloodtype, color: Colors.redAccent),
                ),
                items: _groups
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedGroup = v),
                validator: (v) => v == null ? "Select blood group" : null,
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _reason,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Reason / Notes",
                  prefixIcon:
                      Icon(Icons.note_alt_outlined, color: Colors.redAccent),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 25),
              _loading
                  ? const CircularProgressIndicator(color: Colors.redAccent)
                  : ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: const Text(
                        "Submit Request",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(TextEditingController c, String label, IconData icon,
      {TextInputType keyboard = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.redAccent),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        validator: (v) => v == null || v.isEmpty ? "Required" : null,
      ),
    );
  }
}
