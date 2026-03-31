// lib/screens/user/profile_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  // Controllers for editing
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  // local state
  bool _loading = false;

  // We'll keep current values here for the dialog
  bool _dialogIsDonor = false;
  bool _dialogIsAvailable = false;
  String? _dialogBloodGroup;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _logout(BuildContext context) async {
    await _auth.signOut();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _saveProfileFields(Map<String, dynamic> payload) async {
    final user = _auth.currentUser;
    if (user == null) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No signed in user')));
      return;
    }

    try {
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(payload, SetOptions(merge: true));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      rethrow;
    }
  }

  Future<void> _editProfile(Map<String, dynamic> userData) async {
    // Initialize controllers / local dialog state with current values
    _nameCtrl.text = (userData['name'] ?? '').toString();
    _phoneCtrl.text = (userData['phone'] ?? '').toString();
    _cityCtrl.text = (userData['city'] ?? '').toString();
    _dialogBloodGroup = (userData['bloodGroup'] ?? null) as String?;
    _dialogIsDonor = userData['isDonor'] == true;
    _dialogIsAvailable = userData['isAvailable'] == true;

    final List<String> bloodGroups = [
      'A+',
      'A-',
      'B+',
      'B-',
      'AB+',
      'AB-',
      'O+',
      'O-',
    ];

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
              title: const Text("Edit Profile"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                          labelText: "Name", prefixIcon: Icon(Icons.person)),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: "Phone", prefixIcon: Icon(Icons.phone)),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _cityCtrl,
                      decoration: const InputDecoration(
                          labelText: "City",
                          prefixIcon: Icon(Icons.location_city)),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _dialogBloodGroup,
                      items: <DropdownMenuItem<String?>>[
                        const DropdownMenuItem<String?>(
                            value: null, child: Text('Select blood group')),
                        ...bloodGroups
                            .map((bg) =>
                                DropdownMenuItem(value: bg, child: Text(bg)))
                            .toList(),
                      ],
                      onChanged: (val) =>
                          setDialogState(() => _dialogBloodGroup = val),
                      decoration: const InputDecoration(
                          labelText: "Blood Group",
                          prefixIcon: Icon(Icons.water_drop_outlined)),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: _dialogIsDonor,
                      onChanged: (v) => setDialogState(() {
                        _dialogIsDonor = v ?? false;
                        if (!_dialogIsDonor) _dialogIsAvailable = false;
                      }),
                      title: const Text('Register as a blood donor'),
                      subtitle: const Text(
                          'Allow others to contact you for donation'),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      value: _dialogIsAvailable,
                      onChanged: (v) {
                        if (!_dialogIsDonor && v == true) {
                          showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Register as donor?'),
                              content: const Text(
                                  'You must register as a donor before setting availability. Register now?'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('No')),
                                ElevatedButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Yes')),
                              ],
                            ),
                          ).then((res) {
                            if (res == true) {
                              setDialogState(() {
                                _dialogIsDonor = true;
                                _dialogIsAvailable = true;
                              });
                            }
                          });
                          return;
                        }
                        setDialogState(() => _dialogIsAvailable = v);
                      },
                      title: const Text('Available to donate right now'),
                      subtitle: const Text(
                          'Turn off if you are sick, traveling or recently donated'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    child: const Text("Cancel"),
                    onPressed: () => Navigator.pop(context)),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent),
                  child: const Text("Save"),
                  onPressed: () async {
                    final user = _auth.currentUser;
                    if (user == null) {
                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No signed in user')));
                      return;
                    }

                    try {
                      final payload = <String, dynamic>{
                        'name': _nameCtrl.text.trim(),
                        'phone': _phoneCtrl.text.trim(),
                        'city': _cityCtrl.text.trim(),
                        'bloodGroup': _dialogBloodGroup,
                        'isDonor': _dialogIsDonor,
                        'isAvailable':
                            _dialogIsDonor ? _dialogIsAvailable : false,
                        'profileUpdatedAt': FieldValue.serverTimestamp(),
                      };
                      // consent only when user registers as donor
                      if (_dialogIsDonor) {
                        payload['consent'] = true;
                      } else {
                        // delete consent key if present by using FieldValue.delete
                        payload['consent'] = FieldValue.delete();
                      }

                      await _saveProfileFields(payload);

                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile saved')));
                      Navigator.pop(context);
                    } catch (e) {
                      // error already handled in _saveProfileFields
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _toggleDonorFromHeader(bool target) async {
    final user = _auth.currentUser;
    if (user == null) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No signed in user')));
      return;
    }

    if (!target) {
      // confirm removal
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove donor registration'),
          content: const Text(
              'Are you sure you want to remove donor registration? This will also set availability to unavailable.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Remove')),
          ],
        ),
      );
      if (confirm != true) return;
    }

    try {
      final payload = <String, dynamic>{
        'isDonor': target,
        'isAvailable': target
            ? FieldValue
                .serverTimestamp() /* placeholder - we'll set real boolean next */
            : false,
        'profileUpdatedAt': FieldValue.serverTimestamp(),
      };

      // If marking as donor, set isAvailable to false by default (user can toggle available)
      payload['isAvailable'] = target ? false : false;

      if (target) {
        payload['consent'] = true;
      } else {
        payload['consent'] = FieldValue.delete();
      }

      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(payload, SetOptions(merge: true));

      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(target
                ? 'Registered as donor'
                : 'Removed donor registration')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _toggleAvailableFromHeader(bool target, bool isDonorNow) async {
    final user = _auth.currentUser;
    if (user == null) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No signed in user')));
      return;
    }

    // If trying to set available true but not a donor
    if (target && !isDonorNow) {
      final ask = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Register as donor?'),
          content: const Text(
              'You must register as a donor before marking availability. Register now?'),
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
      if (ask == true) {
        // register as donor and set available true
        try {
          await _firestore.collection('users').doc(user.uid).set({
            'isDonor': true,
            'isAvailable': true,
            'consent': true,
            'profileUpdatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Registered as donor and marked available')));
        } catch (e) {
          if (mounted)
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Failed: $e')));
        }
        return;
      } else {
        // user declined — do nothing
        return;
      }
    }

    try {
      await _firestore.collection('users').doc(user.uid).set({
        'isAvailable': target,
        'profileUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(target ? 'Marked available' : 'Marked unavailable')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Widget _buildInfoTile(IconData icon, String title, String value) {
    return ListTile(
      leading: Icon(icon, color: Colors.redAccent),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Text(
        value,
        style:
            const TextStyle(color: Colors.black87, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(
        height: 1, color: Colors.grey, indent: 16, endIndent: 16);
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(
            title: const Text('My Profile'), backgroundColor: Colors.redAccent),
        body: const Center(child: Text('No signed in user')),
      );
    }
    final String uid = user.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text("My Profile"),
        backgroundColor: Colors.redAccent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final userDoc =
                  await _firestore.collection('users').doc(uid).get();
              if (userDoc.exists) {
                await _editProfile(userDoc.data() as Map<String, dynamic>);
              } else {
                await _editProfile(<String, dynamic>{});
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _firestore.collection('users').doc(uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.redAccent));
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
                child: Text("No profile data found",
                    style: TextStyle(color: Colors.grey, fontSize: 16)));
          }

          final userData = snapshot.data!.data() ?? <String, dynamic>{};

          final name = (userData['name'] ?? 'Unknown User').toString();
          final email = (userData['email'] ?? '').toString();
          final phone = (userData['phone'] ?? 'Not provided').toString();
          final city = (userData['city'] ?? 'Not specified').toString();
          final bloodGroup = (userData['bloodGroup'] ?? 'Unknown').toString();
          final donationCount = (userData['donationCount'] ?? 0).toString();
          final isDonor = userData['isDonor'] == true;
          final isAvailable = userData['isAvailable'] == true;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              children: [
                // PROFILE HEADER
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black12,
                          blurRadius: 10,
                          offset: Offset(0, 3))
                    ],
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                          radius: 50,
                          backgroundColor:
                              const Color.fromARGB(255, 238, 25, 6),
                          child: const Icon(Icons.person,
                              color: Colors.white, size: 60)),
                      const SizedBox(height: 16),
                      Text(name,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(email,
                          style: const TextStyle(
                              fontSize: 14, color: Colors.grey)),
                      const SizedBox(height: 8),
                      // Donor/Availability chips (tappable)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () async {
                              // toggle donor
                              await _toggleDonorFromHeader(!isDonor);
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isDonor
                                    ? Colors.redAccent.withOpacity(0.12)
                                    : Colors.grey.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: isDonor
                                        ? Colors.redAccent
                                        : Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                      isDonor
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isDonor
                                          ? Colors.redAccent
                                          : Colors.grey,
                                      size: 16),
                                  const SizedBox(width: 6),
                                  Text(isDonor ? 'Donor' : 'Register as donor',
                                      style: TextStyle(
                                          color: isDonor
                                              ? Colors.redAccent
                                              : Colors.grey.shade800,
                                          fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () async {
                              await _toggleAvailableFromHeader(
                                  !isAvailable, isDonor);
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isAvailable
                                    ? Colors.green.withOpacity(0.12)
                                    : Colors.grey.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: isAvailable
                                        ? Colors.green
                                        : Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                      isAvailable
                                          ? Icons.check_circle
                                          : Icons.check_circle_outline,
                                      color: isAvailable
                                          ? Colors.green
                                          : Colors.grey,
                                      size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                      isAvailable
                                          ? 'Available'
                                          : 'Mark available',
                                      style: TextStyle(
                                          color: isAvailable
                                              ? Colors.green.shade800
                                              : Colors.grey.shade800)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // INFO CARDS
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black12,
                          blurRadius: 8,
                          offset: Offset(0, 3))
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildInfoTile(Icons.phone, "Phone", phone),
                      _buildDivider(),
                      _buildInfoTile(Icons.location_city, "City", city),
                      _buildDivider(),
                      _buildInfoTile(
                          Icons.bloodtype, "Blood Group", bloodGroup),
                      _buildDivider(),
                      _buildInfoTile(
                          Icons.history, "Donation Count", donationCount),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // POINTS / BADGES CARD
                Container(
                  padding: const EdgeInsets.all(16),
                  width: double.infinity,
                  decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: const [
                      Icon(Icons.emoji_events, color: Colors.white, size: 32),
                      SizedBox(height: 8),
                      Text("Badges & Achievements",
                          style: TextStyle(color: Colors.white, fontSize: 16)),
                      SizedBox(height: 4),
                      Text("Earn points every time you donate blood!",
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                // LOGOUT BUTTON
                ElevatedButton.icon(
                  onPressed: () => _logout(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.logout, color: Colors.white),
                  label: const Text("Logout",
                      style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
