// lib/screens/user/user_dashboard.dart
import 'package:flutter/material.dart';

// --- User Screens ---
import 'home/home_page.dart';
import 'find/find_home_page.dart';
import 'bank/blood_bank_page.dart';
import 'profile/profile_page.dart';
import 'requests/request_blood_page.dart'; // <-- IMPORTANT (use for Floating Button)

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  int _currentIndex = 0;

  // BOTTOM NAV PAGES
  final List<Widget> _pages = [
    const HomePage(),
    const FindHomePage(),
    const BloodBanksPage(),
    const ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5F5),

      // MAIN CONTENT
      body: _pages[_currentIndex],

      // ------------------------------
      // BOTTOM NAVIGATION BAR
      // ------------------------------
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: Colors.redAccent,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), label: "Home"),
          BottomNavigationBarItem(
              icon: Icon(Icons.search_outlined), label: "Find"),
          BottomNavigationBarItem(
              icon: Icon(Icons.local_hospital_outlined), label: "Banks"),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),

      // ------------------------------
      // FLOATING ACTION BUTTON (REQUEST BLOOD)
      // ------------------------------
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.redAccent,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 28),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RequestBloodPage()),
          );
        },
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    );
  }
}
