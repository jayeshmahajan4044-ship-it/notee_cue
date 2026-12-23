import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'document_picker_service.dart';

class _WebDocumentPickerService implements DocumentPickerService {
  @override
  bool get isSupported => true;

  @override
  Future<PickedDocument?> pickDocument() async {
    final document = globalContext.getProperty('document'.toJS) as JSObject?;
    if (document == null) return null;

    final input =
        document.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
    input.setProperty('type'.toJS, 'file'.toJS);
    input.setProperty(
      'accept'.toJS,
      '.txt,.pdf,.eml,.html,.htm,.md,.csv,.json,.ics,.log,text/*,application/pdf'
          .toJS,
    );

    final completer = Completer<PickedDocument?>();

    void completeOnce(PickedDocument? doc) {
      if (!completer.isCompleted) {
        completer.complete(doc);
      }
    }

    final onChange = ((JSAny? _) {
      _readSelectedFile(input, completeOnce);
    }).toJS;

    final onCancel = ((JSAny? _) {
      completeOnce(null);
    }).toJS;

    input.setProperty('onchange'.toJS, onChange);
    input.setProperty('oncancel'.toJS, onCancel);
    input.callMethod<JSAny?>('click'.toJS);

    return completer.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => null,
    );
  }

  Future<void> _readSelectedFile(
    JSObject input,
    void Function(PickedDocument?) completeOnce,
  ) async {
    try {
      final files = input.getProperty('files'.toJS) as JSObject?;
      if (files == null) {
        completeOnce(null);
        return;
      }
      final length =
          (files.getProperty('length'.toJS) as JSNumber?)?.toDartInt ?? 0;
      if (length == 0) {
        completeOnce(null);
        return;
      }
      final file = files.callMethod<JSObject?>('item'.toJS, 0.toJS);
      if (file == null) {
        completeOnce(null);
        return;
      }
      final name =
          (file.getProperty('name'.toJS) as JSString?)?.toDart ?? 'document';
      final mimeType =
          (file.getProperty('type'.toJS) as JSString?)?.toDart ?? '';
      final arrayBuffer = await file
          .callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS)
          .toDart;
      final bytes = Uint8List.view(arrayBuffer.toDart);
      completeOnce(
        PickedDocument(name: name, bytes: bytes, mimeType: mimeType),
      );
    } catch (_) {
      completeOnce(null);
    }
  }
}

DocumentPickerService createPlatformDocumentPicker() =>
    _WebDocumentPickerService();
