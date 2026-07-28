import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('macOS sandbox permits reading user-selected files', () {
    final debugEntitlements = File(
      'macos/Runner/DebugProfile.entitlements',
    ).readAsStringSync();
    final releaseEntitlements = File(
      'macos/Runner/Release.entitlements',
    ).readAsStringSync();

    for (final entitlements in <String>[
      debugEntitlements,
      releaseEntitlements,
    ]) {
      expect(
        entitlements,
        contains('com.apple.security.files.user-selected.read-only'),
      );
    }
  });
}
