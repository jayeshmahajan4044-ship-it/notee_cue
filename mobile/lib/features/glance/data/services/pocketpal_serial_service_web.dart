import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'pocketpal_serial_service.dart';

class _WebPocketPalSerialClient implements PocketPalSerialClient {
  static const int _baudRate = 115200;
  static const Duration _readTimeout = Duration(seconds: 6);

  JSObject? _port;
  bool _connected = false;
  bool _busy = false;

  JSObject? _getSerialObject() {
    final nav = globalContext.getProperty('navigator'.toJS);
    if (nav == null || nav.isUndefinedOrNull) return null;
    final navObj = nav as JSObject;
    if (!navObj.hasProperty('serial'.toJS).toDart) return null;
    final serial = navObj.getProperty('serial'.toJS);
    if (serial == null || serial.isUndefinedOrNull) return null;
    return serial as JSObject;
  }

  @override
  bool get isSupported => _getSerialObject() != null;

  @override
  bool get isConnected => _connected && _port != null;

  @override
  String? get unsupportedReason {
    if (isSupported) return null;
    return 'USB device connection requires a desktop Chromium browser (Chrome or Edge).';
  }

  @override
  Future<PocketPalSyncResult> connect({bool silent = false}) async {
    if (isConnected) {
      return const PocketPalSyncResult(
        success: true,
        message: 'Connected to Notee Glance.',
      );
    }

    final serial = _getSerialObject();
    if (serial == null) {
      return PocketPalSyncResult(
        success: false,
        message: unsupportedReason ?? 'Web Serial is not supported.',
      );
    }

    try {
      JSObject? port;
      if (silent) {
        final ports = await serial
            .callMethod<JSPromise<JSArray<JSObject>>>('getPorts'.toJS)
            .toDart;
        final list = ports.toDart;
        if (list.isEmpty) {
          return const PocketPalSyncResult(
            success: false,
            message: 'No paired device yet.',
          );
        }
        port = list.first;
      } else {
        port = await serial
            .callMethod<JSPromise<JSObject>>('requestPort'.toJS)
            .toDart;
      }

      await _openPort(port);
      _port = port;
      _connected = true;

      return const PocketPalSyncResult(
        success: true,
        message: 'Connected to Notee Glance.',
      );
    } catch (e) {
      _connected = false;
      _port = null;
      final msg = e.toString();
      if (msg.contains('NotFoundError') || msg.contains('AbortError')) {
        return const PocketPalSyncResult(
          success: false,
          message: 'Device selection cancelled.',
        );
      }
      if (msg.contains('NetworkError') || msg.contains('InvalidStateError')) {
        return const PocketPalSyncResult(
          success: false,
          message:
              'Port busy. Close any other serial monitor and try again.',
        );
      }
      return PocketPalSyncResult(
        success: false,
        message: 'Connection failed: $msg',
      );
    }
  }

  Future<void> _openPort(JSObject port) async {
    final openOptions = JSObject()
      ..setProperty('baudRate'.toJS, _baudRate.toJS);
    await port
        .callMethod<JSPromise<JSAny?>>('open'.toJS, openOptions)
        .toDart;

    try {
      final signals = JSObject()
        ..setProperty('dataTerminalReady'.toJS, true.toJS)
        ..setProperty('requestToSend'.toJS, true.toJS);
      await port
          .callMethod<JSPromise<JSAny?>>('setSignals'.toJS, signals)
          .toDart;
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> disconnect() async {
    final port = _port;
    _port = null;
    _connected = false;
    if (port != null) {
      try {
        await port.callMethod<JSPromise<JSAny?>>('close'.toJS).toDart;
      } catch (_) {}
    }
  }

  @override
  Future<PocketPalSyncResult> syncCards(List<String> cards) async {
    final validationError = validatePocketPalCards(cards);
    if (validationError != null) {
      return PocketPalSyncResult(success: false, message: validationError);
    }
    return _writeLineAndReadAck('${cards[0]}|${cards[1]}|${cards[2]}');
  }

  @override
  Future<PocketPalSyncResult> sendCommand(String command) {
    return _writeLineAndReadAck(command.trim());
  }

  Future<PocketPalSyncResult> _writeLineAndReadAck(String lineToWrite) async {
    if (!isConnected) {
      return const PocketPalSyncResult(
        success: false,
        message: 'Device is not connected.',
      );
    }

    if (_busy) {
      return const PocketPalSyncResult(
        success: false,
        message: 'Sync already in progress.',
      );
    }

    _busy = true;
    final port = _port!;
    JSObject? writer;
    JSObject? reader;

    try {
      final payload = '$lineToWrite\n';
      final bytes = Uint8List.fromList(ascii.encode(payload));

      final writable = port.getProperty('writable'.toJS) as JSObject?;
      if (writable == null) {
        await disconnect();
        return const PocketPalSyncResult(
          success: false,
          message: 'Device disconnected.',
        );
      }

      writer = writable.callMethod<JSObject>('getWriter'.toJS);
      await writer
          .callMethod<JSPromise<JSAny?>>('write'.toJS, bytes.toJS)
          .toDart;
      writer.callMethod<JSAny?>('releaseLock'.toJS);
      writer = null;

      final readable = port.getProperty('readable'.toJS) as JSObject?;
      if (readable == null) {
        return const PocketPalSyncResult(
          success: true,
          message: 'Synced to Notee Glance.',
        );
      }

      reader = readable.callMethod<JSObject>('getReader'.toJS);
      final responseBuffer = StringBuffer();
      final deadline = DateTime.now().add(_readTimeout);

      while (DateTime.now().isBefore(deadline)) {
        final remaining = deadline.difference(DateTime.now());
        if (remaining <= Duration.zero) break;

        final readResult = await reader
            .callMethod<JSPromise<JSObject>>('read'.toJS)
            .toDart
            .timeout(remaining);

        final done =
            (readResult.getProperty('done'.toJS) as JSBoolean?)?.toDart ??
                false;
        final value = readResult.getProperty('value'.toJS);

        if (value != null && !value.isUndefinedOrNull) {
          final chunk = (value as JSUint8Array).toDart;
          responseBuffer.write(ascii.decode(chunk, allowInvalid: true));
        }

        final text = responseBuffer.toString();
        final lines = text
            .split(RegExp(r'\r?\n'))
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();

        for (final line in lines) {
          if (line == 'SAVED') {
            return PocketPalSyncResult(
              success: true,
              message: 'Synced to Notee Glance.',
              rawResponse: text.trim(),
            );
          }
          if (line.startsWith('ERROR')) {
            return PocketPalSyncResult(
              success: false,
              message: line,
              rawResponse: text.trim(),
            );
          }
        }

        if (done) break;
      }

      return const PocketPalSyncResult(
        success: false,
        message: 'Timed out waiting for device confirmation.',
      );
    } on TimeoutException {
      return const PocketPalSyncResult(
        success: false,
        message: 'Timed out waiting for device confirmation.',
      );
    } catch (e) {
      await disconnect();
      return PocketPalSyncResult(
        success: false,
        message: 'Device disconnected: ${e.toString()}',
      );
    } finally {
      try {
        if (writer != null) {
          writer.callMethod<JSAny?>('releaseLock'.toJS);
        }
      } catch (_) {}
      try {
        if (reader != null) {
          await reader.callMethod<JSPromise<JSAny?>>('cancel'.toJS).toDart;
          reader.callMethod<JSAny?>('releaseLock'.toJS);
        }
      } catch (_) {}
      _busy = false;
    }
  }

  @override
  Future<PocketPalSyncResult> sendCards(List<String> cards) async {
    if (!isConnected) {
      final conn = await connect(silent: false);
      if (!conn.success) return conn;
    }
    return syncCards(cards);
  }
}

PocketPalSerialClient createPlatformSerialClient() =>
    _WebPocketPalSerialClient();
