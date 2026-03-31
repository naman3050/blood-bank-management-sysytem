import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ManageBloodBankPage extends StatefulWidget {
  const ManageBloodBankPage({super.key});

  @override
  State<ManageBloodBankPage> createState() => _ManageBloodBankPageState();
}

class _ManageBloodBankPageState extends State<ManageBloodBankPage> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  Future<void> _loadExistingData() async {
    final admin = FirebaseAuth.instance.currentUser;
    if (admin == null) return;

    final doc = await FirebaseFirestore.instance
        .collection("blood_banks")
        .doc(admin.uid)
        .get();

    if (doc.exists) {
      final data = doc.data()!;
      _name.text = data['name'] ?? '';
      _city.text = data['city'] ?? '';
      _phone.text = data['phone'] ?? '';
      _email.text = data['email'] ?? '';
      _address.text = data['address'] ?? '';
      _latitude.text = (data['latitude'] ?? '').toString();
      _longitude.text = (data['longitude'] ?? '').toString();
      setState(() {});
    }
  }

  Future<void> _saveBankData() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    final admin = FirebaseAuth.instance.currentUser;
    if (admin == null) return;

    await FirebaseFirestore.instance
        .collection("blood_banks")
        .doc(admin.uid)
        .set({
      'name': _name.text.trim(),
      'city': _city.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'address': _address.text.trim(),
      'latitude': double.tryParse(_latitude.text.trim()) ?? 0.0,
      'longitude': double.tryParse(_longitude.text.trim()) ?? 0.0,
      'createdBy': admin.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    setState(() => _loading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Blood Bank details saved successfully!"),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Manage Blood Bank"),
        backgroundColor: Colors.redAccent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildInput(_name, "Blood Bank Name", Icons.local_hospital),
              _buildInput(_city, "City", Icons.location_city),
              _buildInput(_phone, "Phone", Icons.phone),
              _buildInput(_email, "Email", Icons.email),
              _buildInput(_address, "Address", Icons.location_on),
              Row(
                children: [
                  Expanded(
                      child: _buildInput(_latitude, "Latitude", Icons.map,
                          isNumber: true)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _buildInput(
                          _longitude, "Longitude", Icons.map_outlined,
                          isNumber: true)),
                ],
              ),
              const SizedBox(height: 25),
              _loading
                  ? const CircularProgressIndicator(color: Colors.redAccent)
                  : ElevatedButton(
                      onPressed: _saveBankData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        minimumSize: const Size(double.infinity, 55),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        "Save Blood Bank Info",
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput(
      TextEditingController controller, String label, IconData icon,
      {bool isNumber = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.redAccent),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (val) =>
            val == null || val.isEmpty ? "Required field" : null,
      ),
    );
  }
}
