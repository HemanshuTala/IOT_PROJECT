import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vision_assist_user/models/app_settings.dart';
import 'package:vision_assist_user/models/sensor_data.dart';
import 'package:vision_assist_user/services/huggingface_service.dart';

void main() {
  test('SensorData computes acceleration magnitude and impact threshold', () {
    const calm = SensorData(ax: 0, ay: 0, az: 9.8);
    expect(calm.accelMagnitude, closeTo(9.8, 0.01));
    expect(calm.isPossibleImpact, isFalse);

    const impact = SensorData(ax: 20, ay: 20, az: 10);
    expect(impact.accelMagnitude, greaterThan(25.0));
    expect(impact.isPossibleImpact, isTrue);
  });

  test('HuggingFaceService parses inference API response', () async {
    final mockClient = MockClient((request) async {
      expect(request.headers['Content-Type'], 'image/jpeg');
      return http.Response(
        jsonEncode([
          {'generated_text': 'a person walking on a sidewalk'}
        ]),
        200,
      );
    });

    final service = HuggingFaceService(client: mockClient);
    final result = await service.analyzeImage(
      imageBytes: Uint8List.fromList([1, 2, 3]),
      settings: const AppSettings(),
    );

    expect(result.success, isTrue);
    expect(result.text, 'a person walking on a sidewalk');
  });

  test('HuggingFaceService handles 503 model loading gracefully', () async {
    final mockClient = MockClient((request) async {
      return http.Response('{"error":"Model is loading"}', 503);
    });

    final service = HuggingFaceService(client: mockClient);
    final result = await service.analyzeImage(
      imageBytes: Uint8List.fromList([1, 2, 3]),
      settings: const AppSettings(),
    );

    expect(result.success, isFalse);
    expect(result.isModelLoading, isTrue);
  });
}
