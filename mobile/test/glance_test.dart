import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notee/core/theme/app_theme.dart';
import 'package:notee/features/glance/data/services/cue_deck_store.dart';
import 'package:notee/features/glance/data/services/document_analyzer.dart';
import 'package:notee/features/glance/data/services/document_picker_service.dart';
import 'package:notee/features/glance/data/services/glance_extractor.dart';
import 'package:notee/features/glance/data/services/pocketpal_serial_service.dart';
import 'package:notee/features/glance/presentation/providers/glance_connection_provider.dart';
import 'package:notee/features/glance/presentation/widgets/glance_sync_modal.dart';
import 'package:notee/features/glance/presentation/widgets/pocketpal_oled_preview.dart';
import 'package:notee/features/tasks/data/models/task_model.dart';

TaskModel _makeTask({
  required String title,
  String description = '',
  TaskPriority priority = TaskPriority.medium,
  DateTime? dueDate,
}) {
  final now = DateTime(2026, 12, 22, 10, 0);
  return TaskModel(
    id: 'task-1',
    userId: 'user-1',
    title: title,
    description: description,
    priority: priority,
    dueDate: dueDate,
    isCompleted: false,
    completedAt: null,
    createdAt: now,
    updatedAt: now,
  );
}

void _expectValidPocketPalCards(List<String> cards) {
  expect(cards.length, 3);
  for (final card in cards) {
    expect(card.isNotEmpty, isTrue, reason: 'Card should not be empty');
    expect(card.length <= 21, isTrue, reason: 'Card "$card" exceeds 21 chars');
    expect(card.contains('|'), isFalse, reason: 'Card "$card" contains "|"');
    expect(card, card.toUpperCase(), reason: 'Card "$card" is not uppercase');
    for (final code in card.runes) {
      expect(
        code >= 32 && code <= 126,
        isTrue,
        reason: 'Card "$card" contains non-ASCII char $code',
      );
    }
  }
}

class _FakeSerialClient implements PocketPalSerialClient {
  _FakeSerialClient({
    required this.supported,
    this.unsupportedMsg,
  });

  final bool supported;
  final String? unsupportedMsg;
  bool _connected = false;
  List<String>? lastSentCards;

  @override
  bool get isSupported => supported;

  @override
  bool get isConnected => _connected;

  @override
  String? get unsupportedReason =>
      supported ? null : (unsupportedMsg ?? 'Web Serial not supported');

  @override
  Future<PocketPalSyncResult> connect({bool silent = false}) async {
    if (!supported) {
      return PocketPalSyncResult(success: false, message: unsupportedReason!);
    }
    if (silent) {
      return const PocketPalSyncResult(
        success: false,
        message: 'No paired device yet.',
      );
    }
    _connected = true;
    return const PocketPalSyncResult(
      success: true,
      message: 'Connected to Notee Glance.',
    );
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  @override
  Future<PocketPalSyncResult> syncCards(List<String> cards) async {
    lastSentCards = cards;
    return const PocketPalSyncResult(
      success: true,
      message: 'Synced to Notee Glance.',
      rawResponse: 'SAVED',
    );
  }

  @override
  Future<PocketPalSyncResult> sendCommand(String command) async {
    return const PocketPalSyncResult(
      success: true,
      message: 'Saved.',
      rawResponse: 'SAVED',
    );
  }

  @override
  Future<PocketPalSyncResult> sendCards(List<String> cards) async {
    if (!_connected) {
      final res = await connect();
      if (!res.success) return res;
    }
    return syncCards(cards);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('sanitizeGlanceCard & validatePocketPalCards', () {
    test('normalizes to uppercase ASCII without pipe and max 21 chars', () {
      expect(
        sanitizeGlanceCard('Train | 12951 – Express…'),
        'TRAIN / 12951 - EXPRE',
      );
      expect(sanitizeGlanceCard('  hello   world  '), 'HELLO WORLD');
    });

    test('validates 3-card PocketPal protocol constraints', () {
      expect(
        validatePocketPalCards(['TRN 12951', 'COACH B4', 'SEAT 36']),
        isNull,
      );
      expect(
        validatePocketPalCards(['CARD|1', 'CARD 2', 'CARD 3']),
        isNotNull,
      );
      expect(
        validatePocketPalCards(['', 'CARD 2', 'CARD 3']),
        isNotNull,
      );
      expect(
        validatePocketPalCards([
          'THIS STRING IS OVER 21 CHARS',
          'CARD 2',
          'CARD 3',
        ]),
        isNotNull,
      );
    });
  });

  group('GlanceExtractor offline smart extraction', () {
    test('extracts train ticket details', () {
      final task = _makeTask(
        title: 'Mumbai Rajdhani Train 12951',
        description:
            'Departure 16:55 from Platform 3. Coach B4, Seat 36. PNR: 4521890123.',
      );
      final cards = GlanceExtractor.extractOffline(task);
      _expectValidPocketPalCards(cards);
      expect(cards[0], contains('12951'));
      expect(cards[1], contains('B4'));
      expect(cards[1], contains('36'));
      expect(cards[2], contains('PNR'));
    });

    test('extracts flight boarding details', () {
      final task = _makeTask(
        title: 'Flight AI202 DEL-BOM',
        description: 'Boarding 14:30 at Gate B12, Seat 14A.',
      );
      final cards = GlanceExtractor.extractOffline(task);
      _expectValidPocketPalCards(cards);
      expect(cards[0], contains('AI202'));
      expect(cards[1], contains('B12'));
      expect(cards[1], contains('14A'));
    });

    test('extracts Wi-Fi credentials', () {
      final task = _makeTask(
        title: 'Studio Wi-Fi',
        description: 'SSID: GetflyGuest\nPassword: Robo2026!\n5GHz network',
      );
      final cards = GlanceExtractor.extractOffline(task);
      _expectValidPocketPalCards(cards);
      expect(cards[0], 'WIFI:GETFLYGUEST');
      expect(cards[1], 'PASS:ROBO2026!');
    });

    test('extracts shopping list items', () {
      final task = _makeTask(
        title: 'Shopping List',
        description: '- Almond milk\n- Espresso beans\n- Sourdough bread\n- Eggs',
      );
      final cards = GlanceExtractor.extractOffline(task);
      _expectValidPocketPalCards(cards);
      expect(cards, ['ALMOND MILK', 'ESPRESSO BEANS', 'SOURDOUGH BREAD']);
    });

    test('extracts general meeting details offline', () async {
      final task = _makeTask(
        title: 'Product Sync',
        description: 'Discuss Q1 roadmap at 10:30 in Room 4B.',
        priority: TaskPriority.high,
      );
      final result = await GlanceExtractor().extract(task);
      expect(result.source, GlanceExtractionSource.offline);
      _expectValidPocketPalCards(result.cards);
    });
  });

  group('Glance UI widgets', () {
    testWidgets('PocketPalOledPreview cycles top card on tap', (
      tester,
    ) async {
      var index = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PocketPalOledPreview(
                cards: const ['CARD ONE', 'CARD TWO', 'CARD THREE'],
                cardIndex: index,
                onTap: () => setState(() => index = (index + 1) % 3),
              ),
            ),
          ),
        ),
      );

      expect(find.text('NOTEE GLANCE'), findsOneWidget);
      expect(find.text('CARD ONE'), findsOneWidget);

      await tester.tap(find.byType(PocketPalOledPreview));
      await tester.pump();
      expect(find.text('CARD TWO'), findsOneWidget);
    });

    testWidgets('Glance modal shows clean display and unsupported message', (
      tester,
    ) async {
      final task = _makeTask(
        title: 'Train 12951',
        description: 'Coach B4 Seat 36 PNR 998877',
      );
      final provider = GlanceConnectionProvider(
        serialClient: _FakeSerialClient(
          supported: false,
          unsupportedMsg: 'Web Serial unsupported in Safari.',
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showGlanceSyncModal(context, task: task),
                  child: const Text('Open Glance'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Glance'));
      await tester.pumpAndSettle();

      expect(find.text('Notee Glance'), findsOneWidget);
      expect(find.text('NOTEE GLANCE'), findsOneWidget);
      expect(find.text('Web Serial unsupported in Safari.'), findsOneWidget);
    });

    testWidgets('Glance modal connects once and auto-syncs tasks', (
      tester,
    ) async {
      final fakeSerial = _FakeSerialClient(supported: true);
      final provider = GlanceConnectionProvider(serialClient: fakeSerial);
      final task = _makeTask(
        title: 'Shopping List',
        description: '- Milk\n- Bread\n- Coffee',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showGlanceSyncModal(context, task: task),
                  child: const Text('Open Glance'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Glance'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(fakeSerial.isConnected, isTrue);
      expect(fakeSerial.lastSentCards, ['MILK', 'BREAD', 'COFFEE']);
      expect(find.text('Connected'), findsOneWidget);
    });
  });

  group('DocumentAnalyzer & Smart Queue ranking', () {
    test('extracts bus ticket document details locally', () {
      const content = '''
RedBus E-Ticket Confirmation
Bus 402 Volvo AC Sleeper
23 Dec 2026 21:30
Boarding Point: Majnu Ka Tilla
Seat 14L
PNR: RB992811
''';
      final doc = PickedDocument(
        name: 'bus_ticket.txt',
        bytes: Uint8List.fromList(utf8.encode(content)),
      );
      final analysis = DocumentAnalyzer.analyze(doc);
      expect(analysis.category, 'Bus');
      expect(analysis.suggestedPriority, TaskPriority.high);
      expect(analysis.suggestedDueDate, isNotNull);
      _expectValidPocketPalCards(analysis.glanceCards);
    });

    test('ranks urgent imminent task above low-priority later task', () async {
      final now = DateTime(2026, 12, 23, 10, 0);
      final laterLow = _makeTask(
        title: 'Buy desk plant',
        priority: TaskPriority.low,
        dueDate: now.add(const Duration(days: 3)),
      );
      final imminentHigh = _makeTask(
        title: 'Flight AI202 DEL-BOM',
        description: 'Gate B12 Seat 14A 10:45',
        priority: TaskPriority.high,
        dueDate: now.add(const Duration(minutes: 45)),
      );

      final result = await GlanceExtractor().extractSmartQueue(
        [laterLow, imminentHigh],
        now: now,
      );
      expect(result.focusTaskTitle, 'Flight AI202 DEL-BOM');
      expect(result.urgencyReason, contains('Due in 45m'));
      _expectValidPocketPalCards(result.cards);
    });

    test('shortens long words intelligently without marquee', () {
      final shortened = sanitizeGlanceCard('Departure Platform 3');
      expect(shortened, 'DEP PF 3');
      expect(shortened.length <= 21, isTrue);
    });

    test('CueDeckData puts deck name first and leaves unused slots blank', () {
      const deck = CueDeckData(
        title: 'Groceries',
        items: [
          CueDeckItem(id: '1', text: 'Almond milk', done: true),
          CueDeckItem(id: '2', text: 'Espresso beans'),
          CueDeckItem(id: '3', text: 'Sourdough bread'),
          CueDeckItem(id: '4', text: 'Oat yogurt'),
        ],
      );
      expect(
        deck.toGlanceCards(),
        ['GROCERIES', 'ESPRESSO BEANS', 'SOURDOUGH BREAD'],
      );

      const oneItemDeck = CueDeckData(
        title: 'Shopping & Steps',
        items: [CueDeckItem(id: '1', text: 'Milk')],
      );
      expect(oneItemDeck.toGlanceCards(), ['SHOPPING & STEPS', 'MILK', '']);
    });
  });
}
