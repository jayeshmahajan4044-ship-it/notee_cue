import 'dart:io';

import 'package:file_picker/file_picker.dart';

import 'document_picker_service.dart';

class _NativeDocumentPickerService implements DocumentPickerService {
  @override
  bool get isSupported => true;

  @override
  Future<PickedDocument?> pickDocument() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'txt',
        'pdf',
        'eml',
        'html',
        'htm',
        'md',
        'csv',
        'json',
        'ics',
        'log',
      ],
    );
    if (files.isEmpty) return null;

    final file = files.first;
    if (file.path == null) return null;
    final bytes = await File(file.path!).readAsBytes();

    return PickedDocument(
      name: file.name,
      bytes: bytes,
      mimeType: file.extension ?? '',
    );
  }
}

DocumentPickerService createPlatformDocumentPicker() =>
    _NativeDocumentPickerService();
