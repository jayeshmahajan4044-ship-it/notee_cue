import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../tasks/data/models/task_model.dart';

enum GlanceExtractionSource {
  ai,
  offline,
}

class GlanceExtractionResult {
  const GlanceExtractionResult({
    required this.cards,
    required this.source,
    this.fallbackReason,
    this.focusTaskTitle,
    this.urgencyReason,
  });

  final List<String> cards;
  final GlanceExtractionSource source;
  final String? fallbackReason;
  final String? focusTaskTitle;
  final String? urgencyReason;
}

class RankedGlanceTask {
  const RankedGlanceTask({
    required this.task,
    required this.score,
    required this.reason,
  });

  final TaskModel task;
  final double score;
  final String reason;
}

class GlanceSmartRanker {
  static List<RankedGlanceTask> rankTasks(
    List<TaskModel> tasks, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final active = tasks.where((t) => !t.isCompleted).toList();
    if (active.isEmpty) return const [];

    final ranked = active.map((task) {
      var score = 0.0;
      final reasons = <String>[];

      switch (task.priority) {
        case TaskPriority.high:
          score += 40;
          reasons.add('High priority');
          break;
        case TaskPriority.medium:
          score += 20;
          break;
        case TaskPriority.low:
          score += 5;
          break;
      }

      if (task.dueDate != null) {
        final localDue = task.dueDate!.toLocal();
        final diff = localDue.difference(current);
        final mins = diff.inMinutes;

        if (mins < 0) {
          score += 95;
          reasons.insert(0, 'Overdue');
        } else if (mins <= 30) {
          score += 100;
          reasons.insert(0, 'Due in ${mins}m');
        } else if (mins <= 120) {
          score += 85;
          reasons.insert(0, 'Due in ${mins}m');
        } else if (mins <= 360) {
          score += 65;
          reasons.insert(0, 'Due in ${diff.inHours}h');
        } else if (localDue.year == current.year &&
            localDue.month == current.month &&
            localDue.day == current.day) {
          score += 45;
          reasons.insert(0, 'Today ${DateFormat('HH:mm').format(localDue)}');
        } else if (diff.inHours <= 48) {
          score += 25;
          reasons.insert(0, 'Tomorrow');
        } else if (diff.inDays <= 7) {
          score += 10;
        }
      }

      final upper = '${task.title} ${task.description}'.toUpperCase();
      if (RegExp(
        r'\b(FLIGHT|TRAIN|TRN|BUS|PNR|GATE|BOARDING|COACH|SEAT|PLATFORM|MEETING|ZOOM)\b',
      ).hasMatch(upper)) {
        score += 15;
      }

      return RankedGlanceTask(
        task: task,
        score: score,
        reason: reasons.isEmpty ? 'Active task' : reasons.join(' • '),
      );
    }).toList();

    ranked.sort((a, b) => b.score.compareTo(a.score));
    return ranked;
  }
}

/// Smartly abbreviates common long words so cards fit 128x64 static OLED
/// without marquee scrolling.
String _smartAbbreviate(String text) {
  const replacements = {
    'DEPARTURE': 'DEP',
    'DEPARTING': 'DEP',
    'ARRIVAL': 'ARR',
    'PLATFORM': 'PF',
    'TERMINAL': 'TERM',
    'BOARDING': 'BRD',
    'MEETING': 'MTG',
    'APPOINTMENT': 'APPT',
    'RESERVATION': 'RES',
    'CONFIRMATION': 'CONF',
    'PASSENGER': 'PAX',
    'PASSWORD': 'PASS',
    'MINUTES': 'MIN',
    'TOMORROW': 'TMRW',
    'STATION': 'STN',
    'AIRPORT': 'APT',
    'NUMBER': 'NO',
  };
  var out = text;
  replacements.forEach((longWord, shortWord) {
    out = out.replaceAll(RegExp('\\b$longWord\\b'), shortWord);
  });
  return out;
}

/// Sanitizes any text into a Notee Glance-compatible uppercase ASCII card:
/// 1-21 printable ASCII chars (32..126), no `|` delimiter.
String sanitizeGlanceCard(String input, {String fallback = ''}) {
  final normalized = _smartAbbreviate(
    input
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2192', '->')
        .replaceAll('\u2022', ' ')
        .replaceAll('|', '/')
        .toUpperCase(),
  );

  final buffer = StringBuffer();
  for (final code in normalized.runes) {
    if (code >= 32 && code <= 126 && code != 124) {
      buffer.writeCharCode(code);
    } else if (code == 10 || code == 13 || code == 9) {
      buffer.write(' ');
    }
  }

  final collapsed = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty) {
    return fallback.isEmpty ? '' : sanitizeGlanceCard(fallback);
  }
  if (collapsed.length <= 21) return collapsed;
  return collapsed.substring(0, 21).trimRight();
}

class GlanceExtractor {
  GlanceExtractor({
    Dio? dio,
    String? openRouterApiKey,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                sendTimeout: const Duration(seconds: 6),
              ),
            );

  final Dio _dio;

  static const Set<String> _stopWords = {
    'A', 'AN', 'THE', 'AND', 'OR', 'BUT', 'FOR', 'NOR', 'ON', 'AT', 'TO',
    'FROM', 'BY', 'OF', 'IN', 'WITH', 'IS', 'ARE', 'WAS', 'WERE', 'BE',
    'BEEN', 'THIS', 'THAT', 'THESE', 'THOSE', 'MY', 'YOUR', 'OUR', 'IT',
    'ITS', 'AS', 'INTO', 'ABOUT', 'WILL', 'JUST', 'PLEASE', 'NOTE', 'NOTES',
    'REMEMBER', 'NEED', 'DONT', 'FORGET', 'HAVE', 'HAS', 'HAD', 'GET',
  };

  /// Intelligently ranks all active tasks by present time + priority and
  /// builds 3 static, glanceable cards so a user in a hurry sees what matters now.
  Future<GlanceExtractionResult> extractSmartQueue(
    List<TaskModel> tasks, {
    DateTime? now,
  }) async {
    final ranked = GlanceSmartRanker.rankTasks(tasks, now: now);
    if (ranked.isEmpty) {
      return const GlanceExtractionResult(
        cards: ['NO ACTIVE TASKS', 'ADD A TASK OR', 'UPLOAD A TICKET'],
        source: GlanceExtractionSource.offline,
        urgencyReason: 'No pending tasks',
      );
    }

    final top = ranked.first;
    final topResult = await extract(top.task);

    // If top task is high urgency or has travel/ticket/wifi details, show its
    // critical cards immediately; otherwise blend top 3 ranked tasks so the
    // user sees their top 3 priorities at a glance without clicking.
    final isUrgentSingle = top.score >= 60 || ranked.length == 1;
    if (isUrgentSingle) {
      return GlanceExtractionResult(
        cards: topResult.cards,
        source: topResult.source,
        fallbackReason: topResult.fallbackReason,
        focusTaskTitle: top.task.title,
        urgencyReason: top.reason,
      );
    }

    final blended = <String>[topResult.cards.first];
    for (var i = 1; i < ranked.length && blended.length < 3; i++) {
      final item = ranked[i].task;
      final prefix = item.dueDate != null
          ? '${DateFormat('HH:mm').format(item.dueDate!.toLocal())} '
          : '';
      final card = sanitizeGlanceCard('$prefix${item.title}');
      if (card.isNotEmpty && !blended.contains(card)) {
        blended.add(card);
      }
    }
    for (final c in topResult.cards.skip(1)) {
      if (blended.length >= 3) break;
      if (!blended.contains(c)) blended.add(c);
    }

    return GlanceExtractionResult(
      cards: _finalizeThree(blended, top.task),
      source: topResult.source,
      fallbackReason: topResult.fallbackReason,
      focusTaskTitle: top.task.title,
      urgencyReason: top.reason,
    );
  }

  /// Tries the Notee Cue backend local ML extractor when online, automatically
  /// falling back to the 100% offline smart extractor.
  Future<GlanceExtractionResult> extract(TaskModel task) async {
    final offlineCards = extractOffline(task);
    try {
      final mlCards = await _extractWithBackendMl(task);
      if (mlCards != null) {
        return GlanceExtractionResult(
          cards: mlCards,
          source: GlanceExtractionSource.ai,
        );
      }
      return GlanceExtractionResult(
        cards: offlineCards,
        source: GlanceExtractionSource.offline,
      );
    } catch (_) {
      return GlanceExtractionResult(
        cards: offlineCards,
        source: GlanceExtractionSource.offline,
        fallbackReason: 'Offline or backend unavailable; used offline extractor.',
      );
    }
  }

  Future<List<String>?> _extractWithBackendMl(TaskModel task) async {
    final dueText = task.dueDate != null
        ? DateFormat('dd/MM/yyyy, hh:mm a').format(task.dueDate!.toLocal())
        : '';
    final text = [
      task.title,
      if (dueText.isNotEmpty) 'Date and Time $dueText',
      task.description,
    ].where((s) => s.trim().isNotEmpty).join('\n');

    final response = await _dio.post<Map<String, dynamic>>(
      '${ApiConstants.baseUrl}/ml/extract',
      options: Options(headers: {'Content-Type': 'application/json'}),
      data: {'text': text, 'filename': 'task.txt'},
    );

    final data = response.data?['data'] as Map<String, dynamic>?;
    final rawCards = (data?['glanceCards'] as List<dynamic>?)
        ?.map((e) => sanitizeGlanceCard(e.toString()))
        .where((c) => c.isNotEmpty)
        .toList();

    if (rawCards == null || rawCards.length < 3) return null;
    return rawCards.take(3).toList();
  }

  /// 100% offline deterministic smart extractor.
  /// Always returns 3 uppercase ASCII strings of 1..21 chars without `|`.
  static List<String> extractOffline(TaskModel task) {
    final title = task.title.trim();
    final desc = task.description.trim();
    final combined = [title, desc].where((s) => s.isNotEmpty).join('\n');

    if (combined.isEmpty) {
      return const ['NOTEE GLANCE', 'NO DETAILS SET', 'CHECK NOTEE APP'];
    }

    // 1. Travel / Ticket / Boarding detection
    final travelCards = _tryExtractTravel(title, desc, combined, task.dueDate);
    if (travelCards != null) return _finalizeThree(travelCards, task);

    // 2. Wi-Fi / Credentials detection
    final wifiCards = _tryExtractWifi(title, desc, combined);
    if (wifiCards != null) return _finalizeThree(wifiCards, task);

    // 3. Bullet / Newline / Comma list detection (shopping lists, top-3)
    final listCards = _tryExtractList(title, desc);
    if (listCards != null) return _finalizeThree(listCards, task);

    // 4. Meeting / Appointment / General smart summary
    final generalCards = _extractGeneral(title, desc, task);
    return _finalizeThree(generalCards, task);
  }

  static List<String>? _tryExtractTravel(
    String title,
    String desc,
    String combined,
    DateTime? dueDate,
  ) {
    final upper = combined.toUpperCase();
    final hasTravelCue = RegExp(
      r'\b(TRAIN|TRN|FLIGHT|FLT|BUS|VOLVO|SLEEPER|REDBUS|PNR|COACH|BOGIE|SEAT|BERTH|GATE|PLATFORM|PF|TERMINAL|BOARDING|DEP|DEPART|ARRIVE|EXPRESS|RAJDHANI|SHATABDI|AIR|INDIGO|AIRINDIA)\b',
    ).hasMatch(upper);
    if (!hasTravelCue) return null;

    final trainMatch = RegExp(
      r'\b(?:TRAIN|TRN)\s*(?:NO\.?|#|:)?\s*([A-Z0-9-]{3,10})\b',
    ).firstMatch(upper);
    final flightMatch = RegExp(
      r'\b(?:FLIGHT|FLT)\s*(?:NO\.?|#|:)?\s*((?:[A-Z]{2}|[0-9][A-Z]|[A-Z][0-9])[-\s]?\d{2,5})\b',
    ).firstMatch(upper);
    final airlineCodeMatch = RegExp(
      r'\b(?!(?:PNR|REF|ID|NO)\b)((?:[A-Z]{2}|[0-9][A-Z]|[A-Z][0-9])[-\s]?\d{2,4})\b',
    ).firstMatch(
      upper.replaceAll(
        RegExp(r'\b(?:PNR|BOOKING\s*(?:ID|REF)?|CONF(?:IRMATION)?)\s*(?:NO\.?|#|:|-)?\s*[A-Z0-9-]+\b'),
        '',
      ),
    );
    final trainNumFallback = RegExp(r'\b(\d{5})\b').firstMatch(upper);

    final timeMatch = RegExp(
      r'\b(\d{1,2}:\d{2}\s*(?:AM|PM)?)\b',
    ).firstMatch(upper);
    final coachMatch = RegExp(
      r'\b(?:COACH|CAR|BOGIE)\s*(?:NO\.?|:)?\s*([A-Z0-9]{1,5})\b',
    ).firstMatch(upper);
    final seatMatch = RegExp(
      r'\b(?:SEAT|BERTH)\s*(?:NO\.?|:)?\s*([A-Z0-9/]{1,6})\b',
    ).firstMatch(upper);
    final gateMatch = RegExp(
      r'\b(?:GATE|GT)\s*(?:NO\.?|:)?\s*([A-Z0-9]{1,5})\b',
    ).firstMatch(upper);
    final pfMatch = RegExp(
      r'\b(?:PLATFORM|PF)\s*(?:NO\.?|:)?\s*([A-Z0-9]{1,4})\b',
    ).firstMatch(upper);
    final pnrMatch = RegExp(
      r'\b(?:PNR|BOOKING\s*(?:ID|REF)?|CONF(?:IRMATION)?)\s*(?:NO\.?|#|:|-)?\s*([A-Z0-9-]{4,14})\b',
    ).firstMatch(upper);
    final routeMatch = RegExp(
      r'\b([A-Z]{3})\s*(?:->|TO|-)\s*([A-Z]{3})\b',
    ).firstMatch(upper);

    final cards = <String>[];

    // Card 1: Carrier + Time
    final timeStr = timeMatch?.group(1)?.replaceAll(RegExp(r'\s+'), '') ??
        (dueDate != null
            ? DateFormat('HH:mm').format(dueDate.toLocal())
            : '');
    if (flightMatch != null) {
      final code = flightMatch.group(1)!.replaceAll(RegExp(r'\s+'), '');
      cards.add(
        sanitizeGlanceCard(
          timeStr.isNotEmpty ? 'FLT $code $timeStr' : 'FLIGHT $code',
        ),
      );
    } else if (trainMatch != null) {
      cards.add(
        sanitizeGlanceCard(
          timeStr.isNotEmpty
              ? 'TRN ${trainMatch.group(1)} $timeStr'
              : 'TRAIN ${trainMatch.group(1)}',
        ),
      );
    } else if (airlineCodeMatch != null) {
      final code = airlineCodeMatch.group(1)!.replaceAll(RegExp(r'\s+'), '');
      cards.add(
        sanitizeGlanceCard(timeStr.isNotEmpty ? '$code $timeStr' : code),
      );
    } else if (trainNumFallback != null) {
      cards.add(
        sanitizeGlanceCard(
          timeStr.isNotEmpty
              ? 'TRN ${trainNumFallback.group(1)} $timeStr'
              : 'TRAIN ${trainNumFallback.group(1)}',
        ),
      );
    } else {
      cards.add(sanitizeGlanceCard(title));
    }

    // Card 2: Coach/Gate + Seat
    final c2Parts = <String>[];
    if (coachMatch != null) c2Parts.add('COACH ${coachMatch.group(1)}');
    if (gateMatch != null) c2Parts.add('GATE ${gateMatch.group(1)}');
    if (seatMatch != null) c2Parts.add('SEAT ${seatMatch.group(1)}');
    if (pfMatch != null && c2Parts.length < 2) {
      c2Parts.add('PF ${pfMatch.group(1)}');
    }
    if (c2Parts.isNotEmpty) {
      cards.add(sanitizeGlanceCard(c2Parts.join(' ')));
    } else if (routeMatch != null) {
      cards.add(
        sanitizeGlanceCard('${routeMatch.group(1)}->${routeMatch.group(2)}'),
      );
    }

    // Card 3: PNR or Route or Date
    if (pnrMatch != null) {
      cards.add(sanitizeGlanceCard('PNR ${pnrMatch.group(1)}'));
    } else if (routeMatch != null &&
        !cards.any((c) => c.contains('${routeMatch.group(1)}->'))) {
      cards.add(
        sanitizeGlanceCard('${routeMatch.group(1)}->${routeMatch.group(2)}'),
      );
    } else if (pfMatch != null && !cards.any((c) => c.contains('PF '))) {
      cards.add(sanitizeGlanceCard('PLATFORM ${pfMatch.group(1)}'));
    } else if (dueDate != null) {
      cards.add(
        sanitizeGlanceCard(
          DateFormat('dd MMM HH:mm').format(dueDate.toLocal()),
        ),
      );
    }

    return cards;
  }

  static List<String>? _tryExtractWifi(
    String title,
    String desc,
    String combined,
  ) {
    final upper = combined.toUpperCase();
    if (!RegExp(r'\b(WIFI|WI-FI|SSID|ROUTER|HOTSPOT)\b').hasMatch(upper)) {
      return null;
    }

    final ssidMatch = RegExp(
      r'(?:SSID|NETWORK|WIFI|WI-FI)\s*[:=-]\s*([^\n,;]+)',
      caseSensitive: false,
    ).firstMatch(combined);
    final passMatch = RegExp(
      r'(?:PASS(?:WORD)?|PWD|KEY|PIN)\s*[:=-]\s*([^\n,;]+)',
      caseSensitive: false,
    ).firstMatch(combined);

    if (ssidMatch == null && passMatch == null) return null;

    final cards = <String>[];
    if (ssidMatch != null) {
      cards.add(sanitizeGlanceCard('WIFI:${ssidMatch.group(1)!.trim()}'));
    } else {
      cards.add(sanitizeGlanceCard(title));
    }
    if (passMatch != null) {
      cards.add(sanitizeGlanceCard('PASS:${passMatch.group(1)!.trim()}'));
    }
    final remaining = desc
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where(
          (l) =>
              l.isNotEmpty &&
              !RegExp(r'^(SSID|NETWORK|WIFI|WI-FI|PASS|PWD|KEY)', caseSensitive: false)
                  .hasMatch(l),
        )
        .toList();
    if (remaining.isNotEmpty) {
      cards.add(sanitizeGlanceCard(remaining.first));
    } else {
      cards.add('TAP TO COPY/VIEW');
    }
    return cards;
  }

  static List<String>? _tryExtractList(String title, String desc) {
    final rawLines = desc
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    List<String> items = [];
    final bulletPattern = RegExp(r'^(?:[-*•+]|\d+[.)]|\[[ xX]?\])\s+');
    final hasBullets = rawLines.any((l) => bulletPattern.hasMatch(l));

    if (hasBullets || rawLines.length >= 2) {
      items = rawLines
          .map((l) => l.replaceFirst(bulletPattern, '').trim())
          .where((l) => l.isNotEmpty)
          .toList();
    } else if (desc.contains(',') || desc.contains(';')) {
      items = desc
          .split(RegExp(r'[,;]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    if (items.length < 2) return null;

    final upperTitle = sanitizeGlanceCard(title);
    final isGenericListTitle = RegExp(
      r'\b(SHOPPING|GROCERY|GROCERIES|TODO|TO-DO|TOP 3|LIST|REMINDERS)\b',
    ).hasMatch(upperTitle);

    if (items.length >= 3 && (isGenericListTitle || upperTitle.isEmpty)) {
      return items.take(3).map((i) => sanitizeGlanceCard(i)).toList();
    }

    final result = <String>[];
    if (upperTitle.isNotEmpty) result.add(upperTitle);
    for (final item in items) {
      if (result.length >= 3) break;
      final clean = sanitizeGlanceCard(item);
      if (clean.isNotEmpty && !result.contains(clean)) {
        result.add(clean);
      }
    }
    return result;
  }

  static List<String> _extractGeneral(
    String title,
    String desc,
    TaskModel task,
  ) {
    final cards = <String>[];
    final cleanTitle = sanitizeGlanceCard(title);
    if (cleanTitle.isNotEmpty) {
      cards.add(cleanTitle);
    }

    final upperDesc = desc.toUpperCase();
    // Look for time/room/code/phone/number signals in description
    final timeMatch = RegExp(
      r'\b(\d{1,2}:\d{2}\s*(?:AM|PM)?)\b',
    ).firstMatch(upperDesc);
    final roomOrLinkMatch = RegExp(
      r'\b(ZOOM|MEET|TEAMS|ROOM\s+[A-Z0-9-]+|HALL\s+[A-Z0-9-]+|FLOOR\s+\d+)\b',
    ).firstMatch(upperDesc);
    final codeMatch = RegExp(
      r'\b(?:CODE|ID|PIN|OTP|REF)\s*[:#-]?\s*([A-Z0-9-]{3,12})\b',
    ).firstMatch(upperDesc);

    if (timeMatch != null || task.dueDate != null) {
      final when = timeMatch != null
          ? timeMatch.group(1)!.replaceAll(RegExp(r'\s+'), '')
          : DateFormat('dd MMM HH:mm').format(task.dueDate!.toLocal());
      if (roomOrLinkMatch != null) {
        cards.add(sanitizeGlanceCard('$when ${roomOrLinkMatch.group(1)}'));
      } else {
        cards.add(sanitizeGlanceCard('TIME $when'));
      }
    } else if (roomOrLinkMatch != null) {
      cards.add(sanitizeGlanceCard(roomOrLinkMatch.group(1)!));
    }

    if (codeMatch != null) {
      cards.add(sanitizeGlanceCard('CODE ${codeMatch.group(1)}'));
    }

    // Extract highest-signal phrases from description if we still need cards
    if (desc.isNotEmpty && cards.length < 3) {
      final sentences = desc
          .split(RegExp(r'[.\n;]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList()
        ..sort((a, b) => _sentenceSignalScore(b).compareTo(_sentenceSignalScore(a)));
      for (final sentence in sentences) {
        if (cards.length >= 3) break;
        final keywordSummary = _compressPhrase(sentence);
        if (keywordSummary.isNotEmpty && !cards.contains(keywordSummary)) {
          cards.add(keywordSummary);
        }
      }
    }

    // If title was long and got truncated, put remaining words on a card
    if (cards.length < 3 && title.length > 21) {
      final rest = sanitizeGlanceCard(title.substring(21));
      if (rest.isNotEmpty && !cards.contains(rest)) {
        cards.add(rest);
      }
    }

    return cards;
  }

  static int _sentenceSignalScore(String s) {
    final u = s.toUpperCase();
    var score = 0;
    if (RegExp(r'\d{1,2}:\d{2}').hasMatch(u)) score += 30;
    if (RegExp(r'\d').hasMatch(u)) score += 15;
    if (RegExp(
      r'\b(CALL|PAY|BUY|BRING|MEET|SUBMIT|CHECK|SEND|PICK|BOOK|GATE|SEAT|ROOM|CODE|PIN|OTP|PNR)\b',
    ).hasMatch(u)) {
      score += 20;
    }
    if (s.length <= 21) score += 5;
    return score;
  }

  static String _compressPhrase(String sentence) {
    final cleaned = sanitizeGlanceCard(sentence);
    if (cleaned.length <= 21) return cleaned;

    final tokens = cleaned
        .split(' ')
        .where((w) => w.isNotEmpty && !_stopWords.contains(w))
        .toList();
    if (tokens.isEmpty) return cleaned.substring(0, 21).trimRight();

    final out = StringBuffer();
    for (final token in tokens) {
      final next = out.isEmpty ? token : '${out.toString()} $token';
      if (next.length > 21) break;
      out
        ..clear()
        ..write(next);
    }
    final result = out.toString().trim();
    return result.isNotEmpty ? result : cleaned.substring(0, 21).trimRight();
  }

  static List<String> _finalizeThree(List<String> raw, TaskModel task) {
    final result = <String>[];
    for (final item in raw) {
      final clean = sanitizeGlanceCard(item);
      if (clean.isNotEmpty && !result.contains(clean)) {
        result.add(clean);
      }
      if (result.length == 3) break;
    }

    if (result.length < 3 && task.dueDate != null) {
      final dueCard = sanitizeGlanceCard(
        'DUE ${DateFormat('dd MMM HH:mm').format(task.dueDate!.toLocal())}',
      );
      if (dueCard.isNotEmpty && !result.contains(dueCard)) {
        result.add(dueCard);
      }
    }

    if (result.length < 3) {
      final prioCard = sanitizeGlanceCard(
        'PRIO ${task.priority.label.toUpperCase()}',
      );
      if (!result.contains(prioCard)) result.add(prioCard);
    }

    const padDefaults = ['CHECK NOTEE APP', 'TAP FOR NEXT', 'NOTEE GLANCE READY'];
    for (final pad in padDefaults) {
      if (result.length >= 3) break;
      if (!result.contains(pad)) result.add(pad);
    }

    return result.take(3).toList();
  }
}
