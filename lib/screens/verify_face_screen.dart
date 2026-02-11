import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/face_net_service.dart';
import '../services/face_detector_service.dart';
import '../storage/face_storage.dart';
import '../models/face_data.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class VerifyFaceScreen extends StatefulWidget {
  const VerifyFaceScreen({super.key});

  @override
  State<VerifyFaceScreen> createState() => _VerifyFaceScreenState();
}

class _VerifyFaceScreenState extends State<VerifyFaceScreen> {
  CameraController? _cameraController;
  bool isCameraActive = false;
  bool isProcessing = false;
  List<CameraDescription> cameras = [];
  int selectedCameraIndex = 0;
  
  final FaceDetectorService _faceDetector = FaceDetectorService();
  
  String? matchResult;
  bool? isReal;

  @override
  void initState() {
    super.initState();
    openCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _faceDetector.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Verify Face"),
        actions: isCameraActive
            ? [
                IconButton(
                  icon: const Icon(Icons.flip_camera_android),
                  onPressed: flipCamera,
                  tooltip: "Flip Camera",
                ),
              ]
            : null,
      ),
      body: isCameraActive ? _buildCameraView() : _buildLoadingView(),
    );
  }

  Widget _buildLoadingView() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildCameraView() {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      children: [
        // Camera preview
        Positioned.fill(
          child: CameraPreview(_cameraController!),
        ),

        // Instructions (only show when no result)
        if (matchResult == null)
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                "Position your face and tap to verify",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

        // Result overlay
        if (matchResult != null)
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isReal == true ? Colors.green : Colors.red,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Icon(
                    isReal == true ? Icons.check_circle : Icons.cancel,
                    color: Colors.white,
                    size: 50,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    matchResult!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        matchResult = null;
                        isReal = null;
                      });
                    },
                    child: const Text("Try Again"),
                  ),
                ],
              ),
            ),
          ),

        // Capture button
        if (matchResult == null)
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: FloatingActionButton.large(
                onPressed: isProcessing ? null : captureAndVerify,
                backgroundColor: isProcessing ? Colors.grey : Colors.white,
                child: isProcessing
                    ? const CircularProgressIndicator()
                    : const Icon(Icons.camera, size: 50, color: Colors.black),
              ),
            ),
          ),
      ],
    );
  }

  // Open camera
  Future<void> openCamera() async {
    try {
      cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception("No cameras found");
      }

      // Find front camera first
      selectedCameraIndex = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      if (selectedCameraIndex == -1) selectedCameraIndex = 0;

      await initializeCamera();

      if (mounted) {
        setState(() {
          isCameraActive = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Error: $e")),
        );
      }
    }
  }

  // Initialize camera
  Future<void> initializeCamera() async {
    _cameraController = CameraController(
      cameras[selectedCameraIndex],
      ResolutionPreset.medium,
      enableAudio: false,
    );
    await _cameraController!.initialize();
    if (mounted) setState(() {});
  }

  // Flip between front/back camera
  Future<void> flipCamera() async {
    if (cameras.length < 2) return;

    selectedCameraIndex = (selectedCameraIndex + 1) % cameras.length;
    await _cameraController?.dispose();
    await initializeCamera();
  }

  // Capture and verify face
  Future<void> captureAndVerify() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    setState(() {
      isProcessing = true;
    });

    try {
      // Capture image
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final decodedImage = img.decodeImage(bytes);

      if (decodedImage == null) {
        throw Exception("Failed to decode image");
      }

      // Detect and crop face
      final inputImage = InputImage.fromFilePath(image.path);
      final faces = await _faceDetector.detectFaces(inputImage);

      final validation = _faceDetector.validateFace(faces);
      
      if (!validation.isValid) {
        throw Exception(validation.message);
      }

      final face = faces.first;
      final croppedFace = _faceDetector.cropFace(decodedImage, face.boundingBox);

      // Perform liveness detection
      final livenessMetrics = _faceDetector.analyzeLiveness(croppedFace);
      print("Liveness metrics: $livenessMetrics");

      // Load FaceNet model
      final faceNetService = FaceNetService();
      await faceNetService.loadModel();

      // Get embedding from captured image
      final capturedEmbedding = faceNetService.getEmbedding(croppedFace);

      // Load all stored faces
      final storage = FaceStorage();
      final storedFaces = await storage.loadFaces();

      if (storedFaces.isEmpty) {
        // No faces stored
        setState(() {
          matchResult = "⚠️ No Faces Registered\n\nPlease add faces first\nusing 'Add Face' button";
          isReal = false;
          isProcessing = false;
        });
        faceNetService.close();
        return;
      }

      // Compare with all stored faces
      double threshold = 0.60; // Balanced threshold - allows registered faces with lighting/angle variations
      String? matchedName;
      double bestDistance = double.infinity;

      print("========== FACE COMPARISON ==========");
      print("Comparing captured face with ${storedFaces.length} registered face(s):");
      
      for (var storedFace in storedFaces) {
        double distance = faceNetService.compareFaces(
          capturedEmbedding,
          storedFace.embedding,
        );

        print("  ${storedFace.name}: distance = ${distance.toStringAsFixed(3)} (threshold: $threshold)");

        if (distance < bestDistance) {
          bestDistance = distance;
          if (distance < threshold) {
            matchedName = storedFace.name;
          }
        }
      }

      faceNetService.close();
      print("=====================================");

      // Debug logging
      print("\n========== VERIFICATION RESULTS ==========");
      print("Liveness Metrics:");
      print("  - Sharpness: ${livenessMetrics.sharpness.toStringAsFixed(3)}");
      print("  - Texture: ${livenessMetrics.textureScore.toStringAsFixed(3)}");
      print("  - Color: ${livenessMetrics.colorScore.toStringAsFixed(3)}");
      print("  - Overall Score: ${livenessMetrics.livenessScore.toStringAsFixed(3)}");
      print("  - Is Live: ${livenessMetrics.isLive} (threshold: 0.30)");
      print("");
      print("Face Matching:");
      print("  - Best Distance: ${bestDistance.toStringAsFixed(3)}");
      print("  - Threshold: $threshold");
      print("  - Match Found: ${matchedName != null}");
      if (matchedName != null) {
        print("  - Matched Name: $matchedName");
        print("  - Confidence: ${((1 - bestDistance) * 100).toStringAsFixed(1)}%");
      } else {
        print("  - Result: Unknown person (no match under threshold)");
      }
      print("=========================================\n");

      // Determine result based on matching and liveness
      if (matchedName != null && livenessMetrics.isLive) {
        // Match found and real face - STRICTLY show only the name
        setState(() {
          matchResult = matchedName;
          isReal = true;
          isProcessing = false;
        });
      } else if (matchedName != null && !livenessMetrics.isLive) {
        // Match found but spoof detected - STRICTLY spoof message
        setState(() {
          matchResult = "Spoof Detected";
          isReal = false;
          isProcessing = false;
        });
      } else if (!livenessMetrics.isLive) {
        // No match but also not live - STRICTLY spoof message
        setState(() {
          matchResult = "Spoof Detected";
          isReal = false;
          isProcessing = false;
        });
      } else {
        // No match but face is live - STRICTLY unknown message
        setState(() {
          matchResult = "Unknown - Please Register";
          isReal = false;
          isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          matchResult = "❌ Error\n$e";
          isReal = false;
          isProcessing = false;
        });
      }
    }
  }
}
