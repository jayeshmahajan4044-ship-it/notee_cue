import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../tasks/data/models/task_model.dart';
import '../../data/services/glance_extractor.dart';
import '../../data/services/glance_settings_store.dart';
import '../../data/services/pocketpal_serial_service.dart';

class GlanceConnectionProvider extends ChangeNotifier {
  GlanceConnectionProvider({
    PocketPalSerialClient? serialClient,
    GlanceExtractor? extractor,
    GlanceSettingsStore? settingsStore,
  })  : _serialClient = serialClient ?? createPocketPalSerialClient(),
        _extractor = extractor ?? GlanceExtractor(),
        _settingsStore = settingsStore ?? GlanceSettingsStore();

  final PocketPalSerialClient _serialClient;
  final GlanceExtractor _extractor;
  final GlanceSettingsStore _settingsStore;

  Timer? _timeRefreshTimer;
  Timer? _autoReconnectTimer;
  bool _manualDisconnect = false;
  List<TaskModel> _lastTasks = const [];
  List<String> _currentCards = const [
    'NO ACTIVE TASKS',
    'ADD A TASK OR',
    'UPLOAD A TICKET',
  ];
  String _headerTitle = 'NOTEE GLANCE';
  String _pinnedDeckTitle = '';
  String? _lastSentHeader;
  String? _focusTaskTitle;
  String? _urgencyReason;
  String? _statusMessage;
  bool _isError = false;
  bool _isSyncing = false;
  bool _autoDimIdle = false;
  String? _lastSyncedPayload;

  bool get isSupported => _serialClient.isSupported;
  bool get isConnected => _serialClient.isConnected;
  bool get isSyncing => _isSyncing;
  bool get autoDimIdle => _autoDimIdle;
  String get headerTitle => _headerTitle;
  String get pinnedDeckTitle => _pinnedDeckTitle;
  String? get unsupportedReason => _serialClient.unsupportedReason;
  List<String> get currentCards => _currentCards;
  String? get focusTaskTitle => _focusTaskTitle;
  String? get urgencyReason => _urgencyReason;
  String? get statusMessage => _statusMessage;
  bool get isError => _isError;

  Future<void> initialize() async {
    _autoDimIdle = await _settingsStore.getAutoDimIdle();
    notifyListeners();

    _timeRefreshTimer?.cancel();
    _timeRefreshTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) {
        if (_lastTasks.isNotEmpty && _headerTitle == 'NOTEE GLANCE') {
          syncFromTasks(_lastTasks);
        }
      },
    );

    _autoReconnectTimer?.cancel();
    _autoReconnectTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) {
        if (_serialClient.isSupported && !isConnected && !_manualDisconnect) {
          _trySilentConnect();
        }
      },
    );

    if (!_serialClient.isSupported) return;
    await _trySilentConnect();
  }

  Future<void> _trySilentConnect() async {
    final res = await _serialClient.connect(silent: true);
    if (res.success) {
      _statusMessage = 'Connected';
      _isError = false;
      notifyListeners();
      await _serialClient.sendCommand(_autoDimIdle ? 'DIM:ON' : 'DIM:OFF');
      await _pushCards(_currentCards, force: true);
    }
  }

  Future<void> setAutoDimIdle(bool enabled) async {
    _autoDimIdle = enabled;
    await _settingsStore.setAutoDimIdle(enabled);
    notifyListeners();

    if (isConnected) {
      await _serialClient.sendCommand(enabled ? 'DIM:ON' : 'DIM:OFF');
    }
  }

  Future<bool> connectDevice() async {
    _manualDisconnect = false;
    _isError = false;
    _statusMessage = 'Connecting...';
    notifyListeners();

    final res = await _serialClient.connect(silent: false);
    _statusMessage = res.message;
    _isError = !res.success;
    notifyListeners();

    if (res.success) {
      await _serialClient.sendCommand(_autoDimIdle ? 'DIM:ON' : 'DIM:OFF');
      if (_lastTasks.isNotEmpty && _headerTitle == 'NOTEE GLANCE') {
        await syncFromTasks(_lastTasks, force: true);
      } else {
        await _pushCards(_currentCards, force: true);
      }
    }
    return res.success;
  }

  Future<void> disconnectDevice() async {
    _manualDisconnect = true;
    await _serialClient.disconnect();
    _lastSyncedPayload = null;
    _lastSentHeader = null;
    _statusMessage = 'Disconnected';
    _isError = false;
    notifyListeners();
  }

  Future<void> syncFromTasks(
    List<TaskModel> tasks, {
    bool force = false,
  }) async {
    _lastTasks = List<TaskModel>.unmodifiable(tasks);
    final result = await _extractor.extractSmartQueue(_lastTasks);

    _headerTitle = 'NOTEE GLANCE';
    _pinnedDeckTitle = '';
    _currentCards = result.cards;
    _focusTaskTitle = result.focusTaskTitle;
    _urgencyReason = result.urgencyReason;
    notifyListeners();

    if (!isConnected) return;
    await _pushCards(_currentCards, force: force);
  }

  Future<void> focusTask(TaskModel task) async {
    final result = await _extractor.extract(task);
    _headerTitle = 'NOTEE GLANCE';
    _pinnedDeckTitle = '';
    _currentCards = result.cards;
    _focusTaskTitle = task.title;
    _urgencyReason = result.urgencyReason;
    notifyListeners();

    if (isConnected) {
      await _pushCards(_currentCards, force: true);
    }
  }

  Future<void> pushCueDeck({
    required String title,
    required List<String> items,
  }) async {
    _headerTitle = 'CUE DECK';
    _pinnedDeckTitle = sanitizeGlanceCard(title);
    _currentCards = List<String>.unmodifiable(items);
    _focusTaskTitle = title.trim().isEmpty ? 'Cue Deck' : title.trim();
    _urgencyReason = '${items.length} ${items.length == 1 ? 'item' : 'items'}';
    notifyListeners();

    if (isConnected) {
      await _pushDeck(_pinnedDeckTitle, _currentCards);
    }
  }

  Future<void> _pushDeck(String pinnedTitle, List<String> items) async {
    _isSyncing = true;
    _isError = false;
    notifyListeners();

    if (_lastSentHeader != _headerTitle) {
      await _serialClient.sendCommand('HDR:$_headerTitle');
      _lastSentHeader = _headerTitle;
    }

    final payload = 'DECK:$pinnedTitle|${items.join('|')}';
    final res = await _serialClient.sendCommand(payload);
    _isSyncing = false;
    if (res.success) {
      _lastSyncedPayload = payload;
      _statusMessage = 'Connected • Live Sync Active';
      _isError = false;
    } else {
      _statusMessage = res.message;
      _isError = true;
    }
    notifyListeners();
  }

  Future<void> _pushCards(List<String> cards, {bool force = false}) async {
    final payload = '$_headerTitle|${cards.join('|')}';
    if (!force && payload == _lastSyncedPayload) return;

    _isSyncing = true;
    _isError = false;
    notifyListeners();

    if (_lastSentHeader != _headerTitle) {
      await _serialClient.sendCommand('HDR:$_headerTitle');
      _lastSentHeader = _headerTitle;
    }

    final res = await _serialClient.syncCards(cards);
    _isSyncing = false;
    if (res.success) {
      _lastSyncedPayload = payload;
      _statusMessage = 'Connected • Live Sync Active';
      _isError = false;
    } else {
      _statusMessage = res.message;
      _isError = true;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timeRefreshTimer?.cancel();
    _autoReconnectTimer?.cancel();
    super.dispose();
  }
}
