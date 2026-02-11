import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class FaceRecognizer {
  late Interpreter _interpreter;

  Future<void> loadModel() async {
    _interpreter = await Interpreter.fromAsset(
      'mobilefacenet.tflite',
      options: InterpreterOptions()..threads = 4,
    );
  }

  List<double> getEmbedding(img.Image image) {
    final img.Image resized =
        img.copyResize(image, width: 112, height: 112);

    final Float32List input = Float32List(1 * 112 * 112 * 3);
    int index = 0;

    for (int y = 0; y < 112; y++) {
      for (int x = 0; x < 112; x++) {
        final pixel = resized.getPixel(x, y);
        input[index++] = img.getRed(pixel) / 255.0;
        input[index++] = img.getGreen(pixel) / 255.0;
        input[index++] = img.getBlue(pixel) / 255.0;
      }
    }

    final output = List.filled(192, 0.0).reshape([1, 192]);
    _interpreter.run(input.reshape([1, 112, 112, 3]), output);

    return List<double>.from(output[0]);
  }
}
