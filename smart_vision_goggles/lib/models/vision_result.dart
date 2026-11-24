class VisionResult {
  final String spokenText;
  final bool isHazard;
  final double inferenceTimeSec;
  final String modelId;
  final bool simulated;

  VisionResult({
    required this.spokenText,
    required this.isHazard,
    required this.inferenceTimeSec,
    required this.modelId,
    required this.simulated,
  });

  factory VisionResult.fromJson(Map<String, dynamic> json) {
    return VisionResult(
      spokenText: json['spoken_text'] ?? 'Ahead is a walking path.',
      isHazard: json['is_hazard'] ?? false,
      inferenceTimeSec: (json['inference_time_sec'] as num?)?.toDouble() ?? 0.0,
      modelId: json['model_id'] ?? 'Moondream1',
      simulated: json['simulated'] ?? false,
    );
  }
}
