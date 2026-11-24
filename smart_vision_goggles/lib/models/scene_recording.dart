class SceneRecording {
  final String id;
  final DateTime timestamp;
  final String spokenText;
  final bool isHazard;
  final String promptType;
  final double inferenceTimeSec;
  final String modelId;

  SceneRecording({
    required this.id,
    required this.timestamp,
    required this.spokenText,
    required this.isHazard,
    this.promptType = 'Navigation',
    this.inferenceTimeSec = 0.42,
    this.modelId = 'Moondream VLM 2.0',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'spokenText': spokenText,
        'isHazard': isHazard,
        'promptType': promptType,
        'inferenceTimeSec': inferenceTimeSec,
        'modelId': modelId,
      };

  factory SceneRecording.fromJson(Map<String, dynamic> json) => SceneRecording(
        id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: json['timestamp'] != null
            ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
            : DateTime.now(),
        spokenText: json['spokenText'] ?? '',
        isHazard: json['isHazard'] ?? false,
        promptType: json['promptType'] ?? 'Navigation',
        inferenceTimeSec: (json['inferenceTimeSec'] as num?)?.toDouble() ?? 0.42,
        modelId: json['modelId'] ?? 'Moondream VLM 2.0',
      );
}
