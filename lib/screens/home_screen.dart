import 'package:flutter/material.dart';
import 'add_face_screen.dart';
import 'verify_face_screen.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Interpreter? interpreter;
  bool modelLoaded = false;

  @override
  void initState() {
    super.initState();
    debugPrint("🏠 HomeScreen initState called");
    loadModel();
  }

  Future<void> loadModel() async {
    try {
      debugPrint("⏳ Model loading started");

      // ✅ Correct asset path
      interpreter = await Interpreter.fromAsset('assets/models/mobilefacenet.tflite');

      debugPrint("✅ Model loaded successfully");
      debugPrint(
          "📥 Input shape: ${interpreter!.getInputTensor(0).shape}");
      debugPrint(
          "📤 Output shape: ${interpreter!.getOutputTensor(0).shape}");

      setState(() {
        modelLoaded = true;
      });
    } catch (e) {
      debugPrint("❌ Model load failed: $e");
    }
  }

  @override
  void dispose() {
    interpreter?.close();
    debugPrint("🧹 Interpreter closed");
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Face Recognition"),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [

            /// 🔍 MODEL STATUS
            Text(
              modelLoaded ? "✅ Model Loaded" : "⏳ Loading Model...",
              style: TextStyle(
                color: modelLoaded ? Colors.green : Colors.orange,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 30),

            ElevatedButton(
              onPressed: modelLoaded
                  ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddFaceScreen(), // const removed
                        ),
                      );
                    }
                  : null,
              child: const Text("Add Face"),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: modelLoaded
                  ? () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VerifyFaceScreen(), // const removed
                        ),
                      );
                    }
                  : null,
              child: const Text("Verify Face"),
            ),
          ],
        ),
      ),
    );
  }
}
