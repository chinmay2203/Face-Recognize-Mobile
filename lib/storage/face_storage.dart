import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/face_data.dart';

class FaceStorage {
  static const _key = 'faces';

  // Save or replace face
  Future<void> saveFace(FaceData face) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await loadFaces();

    // Remove old face with same name
    list.removeWhere((f) => f.name == face.name);
    list.add(face);

    await prefs.setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  // Load all saved faces
  Future<List<FaceData>> loadFaces() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_key);

    if (data == null) return [];

    try {
      final decoded = jsonDecode(data) as List;
      return decoded.map((e) => FaceData.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  // Delete face by name
  Future<void> deleteFace(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await loadFaces();
    list.removeWhere((face) => face.name == name);

    await prefs.setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  // Clear all faces
  Future<void> clearFaces() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
