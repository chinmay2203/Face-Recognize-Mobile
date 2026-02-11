import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/face_data.dart';

class FaceStorage {
  static const _key = 'faces';

  /// Save a single face
  Future<void> saveFace(FaceData face) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await loadFaces();

    // Avoid duplicates based on unique id
    list.removeWhere((f) => f.id == face.id);
    list.add(face);

    await prefs.setString(
      _key,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  /// Load all faces
  Future<List<FaceData>> loadFaces() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_key);

    if (data == null) return [];

    try {
      final decoded = jsonDecode(data) as List;
      return decoded.map((e) => FaceData.fromJson(e)).toList();
    } catch (_) {
      // In case of corrupted data
      return [];
    }
  }

  /// Delete a face by its id
  Future<void> deleteFace(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await loadFaces();
    list.removeWhere((face) => face.id == id);

    await prefs.setString(
      _key,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  /// Clear all stored faces
  Future<void> clearFaces() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
