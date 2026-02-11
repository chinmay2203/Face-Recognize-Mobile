import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/face_net_service.dart';
import '../services/face_detector_service.dart';
import '../storage/face_storage.dart';
import '../models/face_data.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class AddFaceScreen extends StatefulWidget {
  const AddFaceScreen({super.key});

  @override
  State<AddFaceScreen> createState() => _AddFaceScreenState();
}

class _AddFaceScreenState extends State<AddFaceScreen> {
  TextEditingController nameController = TextEditingController();
  int capturedCount = 0;
  CameraController? _cameraController;
  List<img.Image> capturedImages = [];
  bool isCameraActive = false;
  bool isProcessing = false;
  List<CameraDescription> cameras = [];
  int selectedCameraIndex = 0;
  
  final FaceDetectorService _faceDetector = FaceDetectorService();

  @override
  void dispose() {
    nameController.dispose();
    _cameraController?.dispose();
    _faceDetector.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Add Face"),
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
      body: isCameraActive ? _buildCameraView() : _buildInputView(),
    );
  }

  Widget _buildInputView() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: "Enter Name",
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: openCamera,
            icon: const Icon(Icons.camera_alt),
            label: const Text("Start Capture"),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
            ),
          ),
        ],
      ),
    );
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

        // Capture counter
        Positioned(
          top: 20,
          left: 0,
          right: 0,
          child: Container(
            color: Colors.black54,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  "Captured: $capturedCount / 5",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Position your face and capture",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Bottom controls
        Positioned(
          bottom: 30,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Cancel button
              FloatingActionButton(
                heroTag: "cancel",
                onPressed: closeCamera,
                backgroundColor: Colors.red,
                child: const Icon(Icons.close),
              ),

              // Capture button
              FloatingActionButton.large(
                heroTag: "capture",
                onPressed: isProcessing || capturedCount >= 5 ? null : captureImage,
                backgroundColor: capturedCount >= 5 ? Colors.grey : Colors.white,
                child: isProcessing
                    ? const CircularProgressIndicator()
                    : const Icon(Icons.camera, size: 40, color: Colors.black),
              ),

              // Done button (only show when 5 captured)
              if (capturedCount >= 5)
                FloatingActionButton(
                  heroTag: "done",
                  onPressed: saveFaces,
                  backgroundColor: Colors.green,
                  child: const Icon(Icons.check),
                )
              else
                const SizedBox(width: 56), // Placeholder for alignment
            ],
          ),
        ),
      ],
    );
  }

  // Open camera
  Future<void> openCamera() async {
    if (nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a name first")),
      );
      return;
    }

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
          capturedCount = 0;
          capturedImages.clear();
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

  // Capture single image
  Future<void> captureImage() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    if (capturedCount >= 5) return;

    setState(() {
      isProcessing = true;
    });

    try {
      final image = await _cameraController!.takePicture();
      final bytes = await image.readAsBytes();
      final decodedImage = img.decodeImage(bytes);

      if (decodedImage != null) {
        // Detect face and crop
        final inputImage = InputImage.fromFilePath(image.path);
        final faces = await _faceDetector.detectFaces(inputImage);
        
        final validation = _faceDetector.validateFace(faces);
        
        if (!validation.isValid) {
          throw Exception(validation.message);
        }
        
        final face = faces.first;
        final croppedFace = _faceDetector.cropFace(decodedImage, face.boundingBox);
        
        capturedImages.add(croppedFace);
        if (mounted) {
          setState(() {
            capturedCount++;
            isProcessing = false;
          });
        }
      }
    } catch (e) {
      print("Error capturing image: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ $e")),
        );
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  // Save all captured faces
  Future<void> saveFaces() async {
    if (capturedImages.isEmpty) return;

    setState(() {
      isProcessing = true;
    });

    try {
      final faceNetService = FaceNetService();
      await faceNetService.loadModel();

      // Use middle image for best quality
      final bestImage = capturedImages[2];
      final embedding = faceNetService.getEmbedding(bestImage);

      await FaceStorage().saveFace(
        FaceData(name: nameController.text, embedding: embedding),
      );

      faceNetService.close();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("✅ ${nameController.text}'s face saved!")),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Error: $e")),
        );
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  // Close camera
  void closeCamera() {
    _cameraController?.dispose();
    _cameraController = null;
    setState(() {
      isCameraActive = false;
      capturedCount = 0;
      capturedImages.clear();
    });
  }
}
