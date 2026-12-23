import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'pocketpal_serial_service.dart';

class _BlePocketPalClient implements PocketPalSerialClient {
  static final Guid _serviceUuid =
      Guid('4fafc201-1fb5-459e-8fcc-c5c9c331914b');
  static final Guid _charUuid =
      Guid('beb5483e-36e1-4688-b7f5-ea07361b26a8');

  BluetoothDevice? _device;
  BluetoothCharacteristic? _txChar;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  bool _connected = false;
  bool _busy = false;

  @override
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  @override
  bool get isConnected => _connected && _txChar != null;

  @override
  String? get unsupportedReason => null;

  @override
  Future<PocketPalSyncResult> connect({bool silent = false}) async {
    if (!isSupported) {
      return const PocketPalSyncResult(
        success: false,
        message: 'Bluetooth not available on this platform.',
      );
    }
    if (isConnected) {
      return const PocketPalSyncResult(
        success: true,
        message: 'Connected wirelessly to Notee Cue.',
      );
    }

    try {
      final adapterState = await FlutterBluePlus.adapterState.first
          .timeout(const Duration(seconds: 3));
      if (adapterState != BluetoothAdapterState.on) {
        if (!silent && Platform.isAndroid) {
          await FlutterBluePlus.turnOn();
        } else {
          return const PocketPalSyncResult(
            success: false,
            message: 'Turn on Bluetooth to connect to Notee Cue.',
          );
        }
      }

      BluetoothDevice? target;

      // 1. Check already-connected system devices first
      final connected = FlutterBluePlus.connectedDevices;
      for (final d in connected) {
        if (d.platformName.toLowerCase().contains('notee')) {
          target = d;
          break;
        }
      }

      // 2. Otherwise scan for the Notee Cue BLE service
      if (target == null) {
        final completer = Completer<BluetoothDevice?>();
        late final StreamSubscription<List<ScanResult>> scanSub;
        scanSub = FlutterBluePlus.scanResults.listen((results) {
          for (final r in results) {
            final name = r.device.platformName.toLowerCase();
            final advName = r.advertisementData.advName.toLowerCase();
            if (name.contains('notee') ||
                advName.contains('notee') ||
                r.advertisementData.serviceUuids.contains(_serviceUuid)) {
              if (!completer.isCompleted) {
                completer.complete(r.device);
              }
              break;
            }
          }
        });

        await FlutterBluePlus.startScan(
          withServices: [_serviceUuid],
          timeout: Duration(seconds: silent ? 3 : 6),
        );

        target = await completer.future.timeout(
          Duration(seconds: silent ? 3 : 6),
          onTimeout: () => null,
        );
        await FlutterBluePlus.stopScan();
        await scanSub.cancel();
      }

      if (target == null) {
        return PocketPalSyncResult(
          success: false,
          message: silent
              ? 'Searching for Notee Cue...'
              : 'Notee Cue not found nearby. Make sure the device is powered on.',
        );
      }

      await target.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 8),
        autoConnect: false,
      );

      final services = await target.discoverServices();
      BluetoothCharacteristic? foundChar;
      for (final s in services) {
        if (s.uuid == _serviceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == _charUuid) {
              foundChar = c;
              break;
            }
          }
        }
      }

      if (foundChar == null) {
        await target.disconnect();
        return const PocketPalSyncResult(
          success: false,
          message: 'Notee Cue BLE service not found on device.',
        );
      }

      await _connSub?.cancel();
      _connSub = target.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _connected = false;
          _txChar = null;
        }
      });

      _device = target;
      _txChar = foundChar;
      _connected = true;

      return const PocketPalSyncResult(
        success: true,
        message: 'Connected wirelessly to Notee Cue.',
      );
    } catch (e) {
      _connected = false;
      _txChar = null;
      return PocketPalSyncResult(
        success: false,
        message: silent
            ? 'Searching for Notee Cue...'
            : 'Bluetooth connection failed: $e',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    await _connSub?.cancel();
    _connSub = null;
    _connected = false;
    _txChar = null;
    final dev = _device;
    _device = null;
    if (dev != null) {
      try {
        await dev.disconnect();
      } catch (_) {}
    }
  }

  @override
  Future<PocketPalSyncResult> syncCards(List<String> cards) async {
    final validationError = validatePocketPalCards(cards);
    if (validationError != null) {
      return PocketPalSyncResult(success: false, message: validationError);
    }
    return _writeLine('${cards[0]}|${cards[1]}|${cards[2]}');
  }

  @override
  Future<PocketPalSyncResult> sendCommand(String command) {
    return _writeLine(command.trim());
  }

  Future<PocketPalSyncResult> _writeLine(String line) async {
    if (!isConnected) {
      return const PocketPalSyncResult(
        success: false,
        message: 'Device is not connected.',
      );
    }
    while (_busy) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (!isConnected) {
        return const PocketPalSyncResult(
          success: false,
          message: 'Device is not connected.',
        );
      }
    }

    _busy = true;
    try {
      final bytes = ascii.encode('$line\n');
      await _txChar!.write(bytes, withoutResponse: false);
      return const PocketPalSyncResult(
        success: true,
        message: 'Synced to Notee Cue.',
        rawResponse: 'SAVED',
      );
    } catch (e) {
      await disconnect();
      return PocketPalSyncResult(
        success: false,
        message: 'Wireless sync failed: $e',
      );
    } finally {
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

PocketPalSerialClient createPlatformSerialClient() => _BlePocketPalClient();
