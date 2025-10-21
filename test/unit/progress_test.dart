// test/unit/progress_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager_app/utils/progress.dart';

void main() {
  group('calculateProgress', () {
    test('renvoie 0 si total = 0', () {
      expect(calculateProgress(0, 0), 0);
    });

    test('renvoie la bonne proportion', () {
      expect(calculateProgress(10, 5), 0.5);
      expect(calculateProgress(4, 2), 0.5);
      expect(calculateProgress(4, 4), 1);
    });
  });
}
