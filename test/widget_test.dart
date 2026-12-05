import 'package:flutter_test/flutter_test.dart';
import 'package:orbito/core/theme/color_palette.dart';
import 'package:orbito/shared/models/common_enums.dart';

void main() {
  test('Common enums and color tokens smoke test', () {
    expect(Priority.high.displayName, 'High');
    expect(TaskStatus.completed.displayName, 'Completed');
    expect(FrequencyType.daily.displayName, 'Every Day');
    expect(CalmColors.lightPrimary, isNotNull);
    expect(CalmColors.darkPrimary, isNotNull);
  });
}
