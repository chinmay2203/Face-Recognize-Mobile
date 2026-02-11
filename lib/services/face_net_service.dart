import 'dart:math';
import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class FaceNetService {
  // Singleton
  static final FaceNetService _instance = FaceNetService._internal();
  factory FaceNetService() => _instance;
  FaceNetService._internal();

  Interpreter? _interpreter;

  bool get isLoaded => _interpreter != null;

  /// Load MobileFaceNet model
  Future<void> loadModel({int threads = 4}) async {
    if (_interpreter != null) return;

    final options = InterpreterOptions()..threads = threads;

    try {
      _interpreter = await Interpreter.fromAsset(
        'assets/models/mobilefacenet.tflite',
        options: options,
      );
      print("✅ MobileFaceNet loaded successfully");
    } catch (e) {
      print("❌ Failed to load model: $e");
      rethrow;
    }
  }

  /// Get 192-D embedding from face image (model outputs 192 dimensions, not 128)
  List<double> getEmbedding(img.Image faceImage) {
    if (_interpreter == null) throw Exception("FaceNet model not loaded");

    // 1. Preprocess: Create a flat Float32List buffer
    // MobileFaceNet needs 112x112x3
    var input = _preprocess(faceImage);
    
    // 2. Reshape input to [1, 112, 112, 3]
    var inputReshaped = input.reshape([1, 112, 112, 3]);

    // 3. Prepare output: [1, 192] - Create as a 2D list (THIS MODEL OUTPUTS 192 DIMS)
    var output = [List<double>.filled(192, 0.0)];

    // 4. Run inference
    _interpreter!.run(inputReshaped, output);
    
    return output[0];
  }

  /// Preprocessing using direct pixel iteration for image package 4.x
  Float32List _preprocess(img.Image image) {
    // Validate input image
    if (image.width == 0 || image.height == 0) {
      throw Exception("Invalid image: width or height is 0");
    }

    // Convert to RGB format explicitly to ensure compatibility
    final img.Image rgbImage = img.Image.from(image);
    
    // MobileFaceNet requires 112x112 input
    final img.Image resized = img.copyResize(rgbImage, width: 112, height: 112);

    // Validate resized image
    if (resized.width != 112 || resized.height != 112) {
      throw Exception("Failed to resize image to 112x112");
    }

    // Create a flat buffer: 112 * 112 * 3 channels
    var buffer = Float32List(112 * 112 * 3);
    int index = 0;

    // Use pixel access by coordinates for more reliable iteration
    for (int y = 0; y < 112; y++) {
      for (int x = 0; x < 112; x++) {
        final pixel = resized.getPixel(x, y);
        
        // Extract RGB values from pixel
        final r = pixel.r;
        final g = pixel.g;
        final b = pixel.b;
        
        // Normalization: (Pixel - 127.5) / 128.0
        buffer[index++] = (r - 127.5) / 128.0;
        buffer[index++] = (g - 127.5) / 128.0;
        buffer[index++] = (b - 127.5) / 128.0;
      }
    }

    // Validate buffer was filled correctly
    if (index != 112 * 112 * 3) {
      throw Exception("Buffer size mismatch. Expected ${112 * 112 * 3}, got $index");
    }

    return buffer;
  }

  /// Compare two embeddings and return distance (lower = more similar)
  double compareFaces(List<double> face1, List<double> face2) {
    if (face1.length != face2.length) {
      throw Exception("Embeddings must have the same length");
    }

    // Calculate Euclidean distance
    double sum = 0.0;
    for (int i = 0; i < face1.length; i++) {
      sum += pow(face1[i] - face2[i], 2);
    }
    return sqrt(sum);
  }

  /// Close interpreter
  void close() {
    _interpreter?.close();
    _interpreter = null;
  }
}