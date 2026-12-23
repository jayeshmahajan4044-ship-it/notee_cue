import 'document_picker_service.dart';

class _StubDocumentPickerService implements DocumentPickerService {
  @override
  bool get isSupported => false;

  @override
  Future<PickedDocument?> pickDocument() async => null;
}

DocumentPickerService createPlatformDocumentPicker() =>
    _StubDocumentPickerService();
