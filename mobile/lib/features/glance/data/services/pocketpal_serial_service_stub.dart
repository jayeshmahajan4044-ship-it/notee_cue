import 'pocketpal_serial_service.dart';

class _StubPocketPalSerialClient implements PocketPalSerialClient {
  @override
  bool get isSupported => false;

  @override
  bool get isConnected => false;

  @override
  String? get unsupportedReason =>
      'USB device connection requires a desktop Chromium browser (Chrome or Edge).';

  @override
  Future<PocketPalSyncResult> connect({bool silent = false}) async {
    return PocketPalSyncResult(
      success: false,
      message: unsupportedReason!,
    );
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<PocketPalSyncResult> syncCards(List<String> cards) async {
    return PocketPalSyncResult(
      success: false,
      message: unsupportedReason!,
    );
  }

  @override
  Future<PocketPalSyncResult> sendCommand(String command) => syncCards([]);

  @override
  Future<PocketPalSyncResult> sendCards(List<String> cards) => syncCards(cards);
}

PocketPalSerialClient createPlatformSerialClient() =>
    _StubPocketPalSerialClient();
