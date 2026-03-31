import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

import 'services/location_service.dart';
import 'screens/role_selection.dart';
import 'screens/user/user_dashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String? userCity;

  @override
  void initState() {
    super.initState();
    _detectCityAndSave();
  }

  Future<void> _detectCityAndSave() async {
    final city = await LocationService.getUserCity();
    setState(() => userCity = city);

    // TEMP USER - REPLACE AFTER LOGIN INTEGRATION
    const String tempUserId = "TEMP_USER";

    if (city != null) {
      await FirebaseFirestore.instance
          .collection("users")
          .doc(tempUserId)
          .set({"city": city}, SetOptions(merge: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    // While detecting city → Show loading screen
    if (userCity == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: CircularProgressIndicator(color: Colors.red),
          ),
        ),
      );
    }

    // ✅ This controls login redirection
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Blood Bank Management System',
          theme: ThemeData(
            primarySwatch: Colors.red,
            scaffoldBackgroundColor: Colors.white,
            useMaterial3: true,
          ),
          // If user is logged in → Dashboard
          // If not → Role Selection → Login → Dashboard
          home:
              snapshot.hasData ? const UserDashboard() : const RoleSelection(),
        );
      },
    );
  }
}
