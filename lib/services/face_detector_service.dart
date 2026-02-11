import 'dart:math';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'dart:ui';

class FaceDetectorService {
  // Singleton
  static final FaceDetectorService _instance = FaceDetectorService._internal();
  factory FaceDetectorService() => _instance;
  FaceDetectorService._internal();

  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      enableClassification: true,
      enableTracking: false,
      enableContours: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  /// Detect faces in an InputImage
  Future<List<Face>> detectFaces(InputImage inputImage) async {
    try {
      return await _faceDetector.processImage(inputImage);
    } catch (e) {
      print('Error detecting faces: $e');
      return [];
    }
  }

  /// Validate if exactly one face is detected and it's good quality
  FaceValidationResult validateFace(List<Face> faces) {
    if (faces.isEmpty) {
      return FaceValidationResult(
        isValid: false,
        message: 'No face detected',
      );
    }

    if (faces.length > 1) {
      return FaceValidationResult(
        isValid: false,
        message: 'Multiple faces detected',
      );
    }

    final face = faces.first;

    // Check if face is too small (too far)
    if (face.boundingBox.width < 100 || face.boundingBox.height < 100) {
      return FaceValidationResult(
        isValid: false,
        message: 'Face too far, move closer',
      );
    }

    // Check if face has good head pose (not too tilted)
    if (face.headEulerAngleY != null) {
      if (face.headEulerAngleY!.abs() > 30) {
        return FaceValidationResult(
          isValid: false,
          message: 'Turn face forward',
        );
      }
    }

    if (face.headEulerAngleZ != null) {
      if (face.headEulerAngleZ!.abs() > 30) {
        return FaceValidationResult(
          isValid: false,
          message: 'Keep head straight',
        );
      }
    }

    return FaceValidationResult(
      isValid: true,
      message: 'Face detected',
      face: face,
    );
  }

  /// Crop face from image using bounding box
  img.Image cropFace(img.Image image, Rect boundingBox) {
    // Add padding around face (20%)
    final padding = 0.2;
    final paddedWidth = boundingBox.width * (1 + padding);
    final paddedHeight = boundingBox.height * (1 + padding);
    
    final left = (boundingBox.left - (paddedWidth - boundingBox.width) / 2).clamp(0, image.width - 1).toInt();
    final top = (boundingBox.top - (paddedHeight - boundingBox.height) / 2).clamp(0, image.height - 1).toInt();
    final width = paddedWidth.clamp(1, image.width - left).toInt();
    final height = paddedHeight.clamp(1, image.height - top).toInt();

    return img.copyCrop(image, x: left, y: top, width: width, height: height);
  }

  /// Analyze face quality for liveness detection
  LivenessMetrics analyzeLiveness(img.Image faceImage) {
    // 1. Sharpness detection using Laplacian variance
    final sharpness = _calculateSharpness(faceImage);
    
    // 2. Texture analysis - real faces have more variation
    final textureScore = _calculateTexture(faceImage);
    
    // 3. Color histogram analysis
    final colorScore = _analyzeColorDistribution(faceImage);

    // Combine metrics for liveness score (0-1, higher = more likely real)
    final livenessScore = (sharpness * 0.3 + textureScore * 0.4 + colorScore * 0.3);

    return LivenessMetrics(
      sharpness: sharpness,
      textureScore: textureScore,
      colorScore: colorScore,
      livenessScore: livenessScore,
      isLive: livenessScore > 0.30, // Balanced threshold - allows real faces in various conditions
    );
  }

  double _calculateSharpness(img.Image image) {
    // Calculate Laplacian variance for blur detection
    // Lower variance = more blur (photo/print)
    // Higher variance = sharper (real face)
    
    int width = image.width;
    int height = image.height;
    
    if (width < 3 || height < 3) return 0.0;
    
    double variance = 0.0;
    int count = 0;
    
    // Sample every 5th pixel for performance
    for (int y = 1; y < height - 1; y += 5) {
      for (int x = 1; x < width - 1; x += 5) {
        var center = image.getPixel(x, y);
        var top = image.getPixel(x, y - 1);
        var bottom = image.getPixel(x, y + 1);
        var left = image.getPixel(x - 1, y);
        var right = image.getPixel(x + 1, y);
        
        // Laplacian operator
        double laplacian = (
          4.0 * _getGray(center) -
          _getGray(top) -
          _getGray(bottom) -
          _getGray(left) -
          _getGray(right)
        ).abs();
        
        variance += laplacian * laplacian;
        count++;
      }
    }
    
    variance = count > 0 ? variance / count : 0;
    
    // Normalize to 0-1 range (empirical values)
    return (variance / 10000).clamp(0.0, 1.0);
  }

  double _calculateTexture(img.Image image) {
    // Real faces have more skin texture variations
    // Photos/screens have smoother, more uniform texture
    
    int width = image.width;
    int height = image.height;
    int variations = 0;
    int samples = 0;
    
    // Sample random adjacent pixels
    for (int y = 0; y < height - 1; y += 3) {
      for (int x = 0; x < width - 1; x += 3) {
        var p1 = image.getPixel(x, y);
        var p2 = image.getPixel(x + 1, y);
        var p3 = image.getPixel(x, y + 1);
        
        int diff1 = (_getGray(p1) - _getGray(p2)).abs().toInt();
        int diff2 = (_getGray(p1) - _getGray(p3)).abs().toInt();
        
        if (diff1 > 5) variations++;
        if (diff2 > 5) variations++;
        samples += 2;
      }
    }
    
    return samples > 0 ? (variations / samples) : 0.0;
  }

  double _analyzeColorDistribution(img.Image image) {
    // Real faces have natural skin tone distribution
    // Photos/screens may have color cast or unusual distribution
    
    Map<int, int> histogram = {};
    int totalPixels = 0;
    
    // Sample pixels
    for (int y = 0; y < image.height; y += 4) {
      for (int x = 0; x < image.width; x += 4) {
        var pixel = image.getPixel(x, y);
        int gray = _getGray(pixel).toInt();
        histogram[gray ~/ 10] = (histogram[gray ~/ 10] ?? 0) + 1;
        totalPixels++;
      }
    }
    
    // Calculate distribution entropy (more spread = more natural)
    double entropy = 0.0;
    histogram.forEach((key, count) {
      double p = count / totalPixels;
      if (p > 0) {
        entropy -= p * (p.logBase(2));
      }
    });
    
    // Normalize entropy (empirical max ~4-5 for natural images)
    return (entropy / 5.0).clamp(0.0, 1.0);
  }

  double _getGray(img.Pixel pixel) {
    return (pixel.r + pixel.g + pixel.b) / 3;
  }

  void dispose() {
    _faceDetector.close();
  }
}

class FaceValidationResult {
  final bool isValid;
  final String message;
  final Face? face;

  FaceValidationResult({
    required this.isValid,
    required this.message,
    this.face,
  });
}

class LivenessMetrics {
  final double sharpness;
  final double textureScore;
  final double colorScore;
  final double livenessScore;
  final bool isLive;

  LivenessMetrics({
    required this.sharpness,
    required this.textureScore,
    required this.colorScore,
    required this.livenessScore,
    required this.isLive,
  });

  @override
  String toString() {
    return 'LivenessMetrics(sharpness: ${sharpness.toStringAsFixed(2)}, '
        'texture: ${textureScore.toStringAsFixed(2)}, '
        'color: ${colorScore.toStringAsFixed(2)}, '
        'score: ${livenessScore.toStringAsFixed(2)}, '
        'isLive: $isLive)';
  }
}

extension LogBase on double {
  double logBase(num base) => log(this) / log(base);
}
