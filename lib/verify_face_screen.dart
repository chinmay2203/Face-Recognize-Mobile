import 'package:flutter/material.dart';

class VerifyFaceScreen extends StatelessWidget {
  const VerifyFaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Verify Face"),
      ),
      body: const Center(
        child: Text(
          "Verify Face Screen",
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
