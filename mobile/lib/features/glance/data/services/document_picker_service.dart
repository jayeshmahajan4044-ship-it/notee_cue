import 'dart:typed_data';

import 'document_picker_service_stub.dart'
    if (dart.library.js_interop) 'document_picker_service_web.dart'
    as impl;

class PickedDocument {
  const PickedDocument({
    required this.name,
    required this.bytes,
    this.mimeType = '',
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;
}

abstract class DocumentPickerService {
  bool get isSupported;
  Future<PickedDocument?> pickDocument();
}

DocumentPickerService createDocumentPickerService() =>
    impl.createPlatformDocumentPicker();
