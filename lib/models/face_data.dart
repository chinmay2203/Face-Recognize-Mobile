class FaceData {
  final String name;           // User name
  final List<double> embedding;

  FaceData({
    required this.name,
    required this.embedding,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'embedding': embedding,
      };

  factory FaceData.fromJson(Map<String, dynamic> json) {
    return FaceData(
      name: json['name'],
      embedding: List<double>.from(json['embedding']),
    );
  }
}
