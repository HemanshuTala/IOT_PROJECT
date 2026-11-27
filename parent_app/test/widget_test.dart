import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist_parent/models/parent_state.dart';

void main() {
  test('SensorSnapshot parses JSON and computes magnitude', () {
    final snap = SensorSnapshot.fromJson({
      'ax': 3.0,
      'ay': 4.0,
      'az': 0.0,
      'gx': 0.1,
      'gy': 0.2,
      'gz': 0.3,
      'btn': true,
    });

    expect(snap.btn, isTrue);
    expect(snap.accelMagnitude, closeTo(5.0, 0.001));
  });
}
