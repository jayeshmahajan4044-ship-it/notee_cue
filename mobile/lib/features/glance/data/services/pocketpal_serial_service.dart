import 'pocketpal_serial_service_stub.dart'
    if (dart.library.js_interop) 'pocketpal_serial_service_web.dart'
    as impl;

class PocketPalSyncResult {
  const PocketPalSyncResult({
    required this.success,
    required this.message,
    this.rawResponse,
  });

  final bool success;
  final String message;
  final String? rawResponse;
}

abstract class PocketPalSerialClient {
  bool get isSupported;
  bool get isConnected;
  String? get unsupportedReason;
  Future<PocketPalSyncResult> connect({bool silent = false});
  Future<void> disconnect();
  Future<PocketPalSyncResult> syncCards(List<String> cards);
  Future<PocketPalSyncResult> sendCommand(String command);
  Future<PocketPalSyncResult> sendCards(List<String> cards);
}

PocketPalSerialClient createPocketPalSerialClient() =>
    impl.createPlatformSerialClient();

/// Validates that cards match Notee Glance's serial protocol:
/// 3 ASCII strings (card 1: 1..21 chars, cards 2-3: 0..21 chars), no `|`.
String? validatePocketPalCards(List<String> cards) {
  if (cards.length != 3) {
    return 'Exactly 3 cards are required.';
  }
  for (var i = 0; i < 3; i++) {
    final card = cards[i].trim();
    if (i == 0 && card.isEmpty) {
      return 'Card 1 cannot be empty.';
    }
    if (card.length > 21) {
      return 'Card ${i + 1} must be at most 21 characters.';
    }
    if (card.contains('|')) {
      return 'Card ${i + 1} cannot contain the "|" character.';
    }
    for (final code in card.runes) {
      if (code < 32 || code > 126) {
        return 'Card ${i + 1} must contain only printable ASCII characters.';
      }
    }
  }
  return null;
}
