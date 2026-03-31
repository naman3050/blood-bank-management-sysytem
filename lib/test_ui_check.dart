import 'package:flutter/material.dart';

void main() {
  runApp(const TestUICheckApp());
}

class TestUICheckApp extends StatelessWidget {
  const TestUICheckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Text(
            "✅ Flutter Test UI is working properly!",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
