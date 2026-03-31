import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'requests/admin_requests_page.dart';
import 'banks/manage_blood_bank_page.dart';
import 'donors/admin_donors_page.dart';
import 'profile/admin_profile_page.dart';

// update path if your role selection file is elsewhere
import '../role_selection.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _index = 0;

  // keep non-const so we can use stateful children without errors
  final List<Widget> _tabs = [
    const AdminRequestsPage(),
    const ManageBloodBankPage(),
    const AdminDonorsPage(),
    const AdminProfilePage(),
  ];

  final List<String> _titles = [
    "Requests",
    "Blood Bank",
    "Donors",
    "Profile",
  ];

  // Safe logout: signs out and removes all previous routes
  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleSelection()),
      (_) => false,
    );
  }

  // Disable back navigation to prevent accidental logout / popping
  Future<bool> _onWillPop() async {
    // return false to prevent navigator pop (back button)
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        // Top-level AppBar (no back button). This prevents
        // child screens showing a leading back arrow that pops the whole route.
        appBar: AppBar(
          title: Text(_titles[_index]),
          backgroundColor: Colors.redAccent,
          automaticallyImplyLeading:
              false, // important: hide any automatic back button
          actions: [
            IconButton(
              tooltip: "Logout",
              icon: const Icon(Icons.logout_outlined),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text("Logout"),
                    content: const Text(
                        "Are you sure you want to logout from admin?"),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text("Cancel")),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text("Logout",
                              style: TextStyle(color: Colors.red))),
                    ],
                  ),
                );
                if (confirm == true) await _logout();
              },
            ),
          ],
        ),
        // use IndexedStack so each tab preserves its state
        body: IndexedStack(
          index: _index,
          children: _tabs,
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          selectedItemColor: Colors.redAccent,
          unselectedItemColor: Colors.grey,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.bloodtype_outlined), label: "Requests"),
            BottomNavigationBarItem(
                icon: Icon(Icons.local_hospital_outlined), label: "Blood Bank"),
            BottomNavigationBarItem(
                icon: Icon(Icons.people_alt_outlined), label: "Donors"),
            BottomNavigationBarItem(
                icon: Icon(Icons.person_outline), label: "Profile"),
          ],
        ),
      ),
    );
  }
}
