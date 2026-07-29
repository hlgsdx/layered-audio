import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/default_media_import_web.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';

void main() {
  test(
    'web session importer keeps supported files in the current session',
    () async {
      final importer = WebSessionMediaImporter(
        picker: _FakePicker(
          ImportSelection.selected(<ImportCandidate>[
            _FakeCandidate('rain.mp3', 12),
          ]),
        ),
        sourceLocator: (_) => 'blob:rain',
      );

      final result = await importer.importIntoProject(
        projectId: ProjectId.parse('web-import-project'),
      );

      expect(result.hasSuccess, isTrue);
      expect(result.items.single.track, isNotNull);
      expect(result.items.single.asset!.managedLocator, 'blob:rain');
    },
  );
}

final class _FakePicker implements LocalFilePicker {
  const _FakePicker(this.selection);

  final ImportSelection selection;

  @override
  Future<ImportSelection> pickAudioFiles() async => selection;
}

final class _FakeCandidate implements ImportCandidate {
  const _FakeCandidate(this.name, this.byteSize);

  @override
  final String name;
  final int byteSize;

  @override
  String get mimeType => 'audio/mpeg';

  @override
  Future<int> length() async => byteSize;

  @override
  Future<DateTime?> lastModified() async => DateTime.utc(2026);

  @override
  Stream<List<int>> openRead() =>
      Stream<List<int>>.value(List<int>.filled(byteSize, 1));
}
