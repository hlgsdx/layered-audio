import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/features/media_library/infrastructure/file_selector_picker.dart';

void main() {
  test('provides an iOS-compatible audio UTI to the file selector', () {
    expect(
      FileSelectorLocalFilePicker.audioTypeGroup.uniformTypeIdentifiers,
      <String>['public.audio'],
    );
  });
}
