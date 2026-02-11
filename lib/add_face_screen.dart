import 'package:flutter/material.dart';

class AddFaceScreen extends StatelessWidget {
  const AddFaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Add Face"),
      ),
      body: const Center(
        child: Text(
          "Add Face Screen",
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
