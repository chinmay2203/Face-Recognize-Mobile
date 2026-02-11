import 'package:flutter/material.dart';
import '../services/facenet_service.dart';
import 'verify_face_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initModel();
  }

  Future<void> _initModel() async {
    try {
      await FaceNetService().loadModel();
      debugPrint("✅ MobileFaceNet loaded");
    } catch (e) {
      debugPrint("❌ Model load error: $e");
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Face Recognition")),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const VerifyFaceScreen(),
              ),
            );
          },
          child: const Text("Verify Face"),
        ),
      ),
    );
  }
}
