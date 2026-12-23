import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'glance_extractor.dart';

class CueDeckItem {
  const CueDeckItem({
    required this.id,
    required this.text,
    this.done = false,
  });

  final String id;
  final String text;
  final bool done;

  CueDeckItem copyWith({String? text, bool? done}) {
    return CueDeckItem(
      id: id,
      text: text ?? this.text,
      done: done ?? this.done,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'done': done,
      };

  factory CueDeckItem.fromJson(Map<String, dynamic> json) {
    return CueDeckItem(
      id: (json['id'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      done: json['done'] == true,
    );
  }
}

class CueDeckData {
  const CueDeckData({
    this.title = 'Shopping & Steps',
    this.items = const [],
  });

  final String title;
  final List<CueDeckItem> items;

  List<String> toGlanceCards() {
    final deckHeader = sanitizeGlanceCard(title, fallback: 'CUE DECK');
    final active = items.where((i) => !i.done).toList();
    if (items.isNotEmpty && active.isEmpty) {
      return [deckHeader, 'ALL ITEMS DONE!', ''];
    }
    if (active.isEmpty) {
      return [deckHeader, 'NO ITEMS YET', ''];
    }

    final cards = <String>[deckHeader];
    for (final item in active) {
      final clean = sanitizeGlanceCard(item.text);
      if (clean.isNotEmpty && !cards.contains(clean)) {
        cards.add(clean);
      }
      if (cards.length == 3) break;
    }

    while (cards.length < 3) {
      cards.add('');
    }
    return cards;
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory CueDeckData.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    return CueDeckData(
      title: (json['title'] ?? 'Shopping & Steps').toString(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(CueDeckItem.fromJson)
          .toList(),
    );
  }
}

class CueDeckStore {
  static const String _prefKey = 'notee_cue_deck_v1';

  Future<CueDeckData> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    if (raw == null || raw.isEmpty) {
      return const CueDeckData();
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return CueDeckData.fromJson(decoded);
    } catch (_) {
      return const CueDeckData();
    }
  }

  Future<void> save(CueDeckData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, jsonEncode(data.toJson()));
  }
}
