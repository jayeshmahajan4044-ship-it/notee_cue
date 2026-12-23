import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../tasks/data/models/task_model.dart';
import 'document_picker_service.dart';
import 'glance_extractor.dart';

class DocumentAnalysisResult {
  const DocumentAnalysisResult({
    required this.fileName,
    required this.category,
    required this.suggestedTitle,
    required this.suggestedDescription,
    required this.suggestedPriority,
    required this.glanceCards,
    this.suggestedDueDate,
    this.readableTextFound = true,
  });

  final String fileName;
  final String category;
  final String suggestedTitle;
  final String suggestedDescription;
  final TaskPriority suggestedPriority;
  final List<String> glanceCards;
  final DateTime? suggestedDueDate;
  final bool readableTextFound;
}

class DocumentAnalyzer {

  /// Calls the Notee Cue backend local ML model (`POST /ml/extract`) to parse
  /// PDFs/documents and extract important features + 21-char OLED cards,
  /// falling back automatically to the on-device offline analyzer.
  static Future<DocumentAnalysisResult> analyzeWithAi(
    PickedDocument doc, {
    String? openRouterApiKey,
    Dio? dio,
  }) async {
    final local = analyze(doc);
    final rawText = extractReadableText(doc).trim();

    try {
      final client = dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 15),
            ),
          );

      final isBinaryOrPdf = doc.name.toLowerCase().endsWith('.pdf') ||
          (doc.bytes.length >= 4 &&
              doc.bytes[0] == 0x25 &&
              doc.bytes[1] == 0x50 &&
              doc.bytes[2] == 0x44 &&
              doc.bytes[3] == 0x46);

      final payload = <String, dynamic>{
        'filename': doc.name,
        if (rawText.isNotEmpty)
          'text': rawText.length > 12000 ? rawText.substring(0, 12000) : rawText,
        if (isBinaryOrPdf && doc.bytes.length <= 4 * 1024 * 1024)
          'fileBase64': base64Encode(doc.bytes),
      };

      final response = await client.post<Map<String, dynamic>>(
        '${ApiConstants.baseUrl}/ml/extract',
        options: Options(
          headers: {'Content-Type': 'application/json'},
        ),
        data: payload,
      );

      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) return local;

      final mlTitle = (data['title'] ?? '').toString().trim();
      final mlNotes = (data['summaryNotes'] ?? '').toString().trim();
      final mlCategory = (data['category'] ?? local.category).toString().trim();
      final mlPriority = TaskPriority.fromApi(data['priority']?.toString());
      final rawCards = (data['glanceCards'] as List<dynamic>?)
              ?.map((e) => sanitizeGlanceCard(e.toString()))
              .where((c) => c.isNotEmpty)
              .toList() ??
          const [];

      DateTime? parsedDue = local.suggestedDueDate;
      final dueDateStr = data['dueDate']?.toString();
      if (dueDateStr != null && dueDateStr.isNotEmpty) {
        final dueTimeStr = data['dueTime']?.toString();
        final combined = (dueTimeStr != null && dueTimeStr.isNotEmpty)
            ? '${dueDateStr}T$dueTimeStr:00'
            : '${dueDateStr}T09:00:00';
        parsedDue = DateTime.tryParse(combined) ?? parsedDue;
      }

      if (rawCards.length < 3 || mlTitle.isEmpty) return local;

      final prettyCategory = mlCategory.isEmpty
          ? local.category
          : '${mlCategory[0].toUpperCase()}${mlCategory.substring(1)}';

      return DocumentAnalysisResult(
        fileName: doc.name,
        category: prettyCategory,
        suggestedTitle: mlTitle,
        suggestedDescription:
            mlNotes.isEmpty ? local.suggestedDescription : mlNotes,
        suggestedPriority: mlPriority,
        suggestedDueDate: parsedDue,
        glanceCards: rawCards.take(3).toList(),
        readableTextFound: true,
      );
    } catch (_) {
      return local;
    }
  }

  static DocumentAnalysisResult analyze(PickedDocument doc) {
    final rawText = extractReadableText(doc);
    final lowerName = doc.name.toLowerCase();

    if (rawText.trim().isEmpty) {
      final baseTitle = _cleanFileName(doc.name);
      final fallbackTask = TaskModel(
        id: 'doc-preview',
        userId: '',
        title: baseTitle,
        description: 'Uploaded ${doc.name}',
        priority: TaskPriority.medium,
        dueDate: null,
        isCompleted: false,
        completedAt: null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      return DocumentAnalysisResult(
        fileName: doc.name,
        category: 'Document',
        suggestedTitle: baseTitle,
        suggestedDescription:
            'Attached ${doc.name}. (Compressed/scanned file: add key ticket or note details here if needed.)',
        suggestedPriority: TaskPriority.medium,
        glanceCards: GlanceExtractor.extractOffline(fallbackTask),
        readableTextFound: false,
      );
    }

    final category = _detectCategory(rawText, lowerName);
    final dueDate = _extractDateTime(rawText);
    final title = _buildTitle(rawText, category, doc.name);
    final description = _buildConciseNotes(rawText, category);
    final priority =
        (category == 'Flight' || category == 'Train' || category == 'Bus')
            ? TaskPriority.high
            : (dueDate != null &&
                    dueDate.difference(DateTime.now()).inHours <= 24
                ? TaskPriority.high
                : TaskPriority.medium);

    final syntheticTask = TaskModel(
      id: 'doc-preview',
      userId: '',
      title: title,
      description: description,
      priority: priority,
      dueDate: dueDate,
      isCompleted: false,
      completedAt: null,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    return DocumentAnalysisResult(
      fileName: doc.name,
      category: category,
      suggestedTitle: title,
      suggestedDescription: description,
      suggestedPriority: priority,
      suggestedDueDate: dueDate,
      glanceCards: GlanceExtractor.extractOffline(syntheticTask),
      readableTextFound: true,
    );
  }

  static String extractReadableText(PickedDocument doc) {
    final lowerName = doc.name.toLowerCase();
    final bytes = doc.bytes;
    if (bytes.isEmpty) return '';

    if (lowerName.endsWith('.pdf') ||
        doc.mimeType.toLowerCase().contains('pdf')) {
      return _extractPdfText(bytes);
    }

    final decoded = utf8.decode(bytes, allowMalformed: true);
    if (lowerName.endsWith('.html') ||
        lowerName.endsWith('.htm') ||
        doc.mimeType.toLowerCase().contains('html')) {
      return _stripHtml(decoded);
    }

    if (lowerName.endsWith('.ics')) {
      return _extractIcsText(decoded);
    }

    return decoded;
  }

  static String _extractPdfText(Uint8List bytes) {
    final raw = latin1.decode(bytes, allowInvalid: true);
    final decompressedStreams = <String>[];
    final cmap = <int, String>{};

    // 1. Decompress all FlateDecode / zlib streams inside the PDF
    var searchPos = 0;
    while (true) {
      final streamIdx = raw.indexOf('stream', searchPos);
      if (streamIdx < 0) break;
      var dataStart = streamIdx + 6;
      if (dataStart < raw.length && raw.codeUnitAt(dataStart) == 13) dataStart++;
      if (dataStart < raw.length && raw.codeUnitAt(dataStart) == 10) dataStart++;
      final endIdx = raw.indexOf('endstream', dataStart);
      if (endIdx < 0) break;

      var dataEnd = endIdx;
      while (dataEnd > dataStart &&
          (raw.codeUnitAt(dataEnd - 1) == 10 ||
              raw.codeUnitAt(dataEnd - 1) == 13)) {
        dataEnd--;
      }

      if (dataEnd > dataStart) {
        final slice = bytes.sublist(dataStart, dataEnd);
        String? streamText;
        try {
          final inflated = const ZLibDecoder().decodeBytes(slice);
          streamText = latin1.decode(inflated, allowInvalid: true);
        } catch (_) {
          final rawChunk = raw.substring(dataStart, dataEnd);
          if (rawChunk.contains('Tj') ||
              rawChunk.contains('TJ') ||
              rawChunk.contains('begincmap')) {
            streamText = rawChunk;
          }
        }
        if (streamText != null) {
          if (streamText.contains('begincmap') ||
              streamText.contains('beginbfchar') ||
              streamText.contains('beginbfrange')) {
            _parseToUnicodeCMap(streamText, cmap);
          } else {
            decompressedStreams.add(streamText);
          }
        }
      }
      searchPos = endIdx + 9;
    }

    final extracted = <String>[];

    void collectTextFromChunk(String chunk) {
      // Join TJ arrays/lines per BT..ET block or line so split glyphs form words
      final tjPattern = RegExp(r'\(((?:\\.|[^()\\]){1,200})\)');
      for (final match in tjPattern.allMatches(chunk)) {
        final unescaped = _unescapePdfLiteral(match.group(1)!);
        final decoded = _decodePdfStringIfUtf16(unescaped).trim();
        if (_isUsefulPdfToken(decoded) && _isReadableEnglishText(decoded)) {
          extracted.add(decoded);
        }
      }

      // Decode hex strings <...> using ToUnicode CMap if available, else UTF-16BE/ASCII
      final hexLine = StringBuffer();
      final hexPattern = RegExp(r'<([0-9A-Fa-f\s]{2,400})>');
      for (final match in hexPattern.allMatches(chunk)) {
        final decoded = _decodePdfHexString(match.group(1)!, cmap: cmap);
        if (decoded.isEmpty) continue;
        if (cmap.isNotEmpty) {
          hexLine.write(decoded);
        } else {
          final trimmed = decoded.trim();
          if (_isUsefulPdfToken(trimmed) && _isReadableEnglishText(trimmed)) {
            extracted.add(trimmed);
          }
        }
      }
      if (cmap.isNotEmpty && hexLine.isNotEmpty) {
        for (final part in hexLine.toString().split(RegExp(r'\r?\n+'))) {
          final cleaned = part.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (_isUsefulPdfToken(cleaned) && _isReadableEnglishText(cleaned)) {
            extracted.add(cleaned);
          }
        }
      }
    }

    for (final stream in decompressedStreams) {
      // Process each BT..ET text object separately so lines don't merge
      final btBlocks = RegExp(r'BT\b([\s\S]*?)\bET\b').allMatches(stream);
      if (btBlocks.isNotEmpty) {
        for (final block in btBlocks) {
          final blockText = block.group(1)!;
          // Split on Td/TD/T*/Tm positioning to preserve visual lines
          final subLines = blockText.split(RegExp(r'\b(?:T\*|TD|Td|Tm)\b'));
          for (final sub in subLines) {
            collectTextFromChunk(sub);
          }
        }
      } else {
        collectTextFromChunk(stream);
      }
    }

    // 2. Also scan uncompressed PDF body if streams yielded nothing
    if (extracted.isEmpty) {
      collectTextFromChunk(raw);
    }

    return _normalizeLabelPairs(extracted.join('\n'));
  }

  static void _parseToUnicodeCMap(String cmapText, Map<int, String> cmap) {
    // Parse beginbfchar ... endbfchar: <srcHex> <dstHex>
    for (final block
        in RegExp(r'beginbfchar([\s\S]*?)endbfchar').allMatches(cmapText)) {
      for (final m in RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>')
          .allMatches(block.group(1)!)) {
        final src = int.tryParse(m.group(1)!, radix: 16);
        final dst = _hexToUnicodeString(m.group(2)!);
        if (src != null && dst.isNotEmpty) {
          cmap[src] = dst;
        }
      }
    }

    // Parse beginbfrange ... endbfrange: <start> <end> <dstStart>
    for (final block
        in RegExp(r'beginbfrange([\s\S]*?)endbfrange').allMatches(cmapText)) {
      for (final m in RegExp(
        r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>',
      ).allMatches(block.group(1)!)) {
        final start = int.tryParse(m.group(1)!, radix: 16);
        final end = int.tryParse(m.group(2)!, radix: 16);
        final dstStart = int.tryParse(m.group(3)!, radix: 16);
        if (start != null &&
            end != null &&
            dstStart != null &&
            end >= start &&
            (end - start) <= 512) {
          for (var c = start; c <= end; c++) {
            cmap[c] = String.fromCharCode(dstStart + (c - start));
          }
        }
      }
    }
  }

  static String _hexToUnicodeString(String hex) {
    if (hex.isEmpty || hex.length.isOdd) return '';
    final out = StringBuffer();
    if (hex.length <= 4) {
      final code = int.tryParse(hex, radix: 16);
      if (code != null && (code >= 32 && code <= 126 || code == 10)) {
        out.writeCharCode(code);
      }
      return out.toString();
    }
    for (var i = 0; i + 3 < hex.length; i += 4) {
      final code = int.tryParse(hex.substring(i, i + 4), radix: 16);
      if (code != null && (code >= 32 && code <= 126 || code == 10)) {
        out.writeCharCode(code);
      }
    }
    return out.toString();
  }

  static String _unescapePdfLiteral(String s) {
    return s
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', ' ')
        .replaceAll(r'\t', ' ')
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', r'\');
  }

  static String _decodePdfStringIfUtf16(String s) {
    if (s.length >= 4 &&
        s.codeUnitAt(0) == 0xFE &&
        s.codeUnitAt(1) == 0xFF) {
      final out = StringBuffer();
      for (var i = 2; i + 1 < s.length; i += 2) {
        final code = (s.codeUnitAt(i) << 8) | s.codeUnitAt(i + 1);
        if (code >= 32 && code <= 126) {
          out.writeCharCode(code);
        } else if (code == 10 || code == 13) {
          out.write(' ');
        }
      }
      return out.toString();
    }
    return s;
  }

  static String _decodePdfHexString(
    String hexRaw, {
    Map<int, String> cmap = const {},
  }) {
    final hex = hexRaw.replaceAll(RegExp(r'\s+'), '');
    if (hex.length < 2 || hex.length.isOdd) return '';

    if (cmap.isNotEmpty && hex.length >= 4 && hex.length % 4 == 0) {
      final mapped = StringBuffer();
      var hits = 0;
      for (var i = 0; i + 3 < hex.length; i += 4) {
        final gid = int.tryParse(hex.substring(i, i + 4), radix: 16);
        if (gid != null && cmap.containsKey(gid)) {
          mapped.write(cmap[gid]);
          hits++;
        }
      }
      if (hits > 0) return mapped.toString();
    }

    final bytes = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      final b = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (b == null) return '';
      bytes.add(b);
    }
    if (bytes.length >= 4 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final out = StringBuffer();
      for (var i = 2; i + 1 < bytes.length; i += 2) {
        final code = (bytes[i] << 8) | bytes[i + 1];
        if (code >= 32 && code <= 126) {
          out.writeCharCode(code);
        } else if (code == 10 || code == 13) {
          out.write(' ');
        }
      }
      return out.toString();
    }
    return String.fromCharCodes(bytes);
  }

  static bool _isReadableEnglishText(String s) {
    if (s.length < 2) return false;
    var asciiPrintable = 0;
    var alphaNum = 0;
    for (final code in s.runes) {
      if (code >= 32 && code <= 126) {
        asciiPrintable++;
        if ((code >= 48 && code <= 57) ||
            (code >= 65 && code <= 90) ||
            (code >= 97 && code <= 122)) {
          alphaNum++;
        }
      } else if (code != 10 && code != 13 && code != 9) {
        // Reject garbled Latin-1 / CIDFont glyph bytes
        return false;
      }
    }
    return alphaNum >= 2 && asciiPrintable * 10 >= s.runes.length * 9;
  }

  /// Joins PDF table labels that appear on their own line with the next value
  /// line (e.g., "PNR\n4521890" -> "PNR: 4521890").
  static String _normalizeLabelPairs(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final labelOnly = RegExp(
      r'^(PNR|SEAT|COACH|GATE|PLATFORM|PF|TERMINAL|FLIGHT|TRAIN|BUS|DATE|TIME|DEP|DEPARTURE|BOARDING|SSID|PASSWORD|PASS|BOOKING\s*(?:ID|REF)?|CONF(?:IRMATION)?)\s*:?$',
      caseSensitive: false,
    );
    final merged = <String>[];
    for (var i = 0; i < lines.length; i++) {
      if (labelOnly.hasMatch(lines[i]) && i + 1 < lines.length) {
        final cleanLabel = lines[i].replaceAll(':', '').trim();
        merged.add('$cleanLabel: ${lines[i + 1]}');
        i++;
      } else {
        merged.add(lines[i]);
      }
    }
    return merged.join('\n');
  }

  static bool _isUsefulPdfToken(String s) {
    if (s.length < 2) return false;
    final lower = s.toLowerCase();
    if (s.startsWith('/') ||
        lower == 'adobe' ||
        lower == 'ucs' ||
        lower == 'identity' ||
        lower.contains('wkhtmltopdf') ||
        RegExp(r'^d:\d{12,}').hasMatch(lower) ||
        s.contains('obj') ||
        s.contains('endobj') ||
        s.contains('xref') ||
        s.contains('FlateDecode') ||
        s.contains('PDF-1.')) {
      return false;
    }
    return RegExp(r'[A-Za-z0-9]{2,}').hasMatch(s);
  }

  static String _stripHtml(String html) {
    return html
        .replaceAll(
          RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>|</li>|</tr>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static String _extractIcsText(String ics) {
    final lines = ics.split(RegExp(r'\r?\n'));
    final out = <String>[];
    for (final line in lines) {
      if (line.startsWith('SUMMARY:') ||
          line.startsWith('LOCATION:') ||
          line.startsWith('DESCRIPTION:') ||
          line.startsWith('DTSTART')) {
        out.add(line.replaceFirst(RegExp(r'^[A-Z0-9;=-]+:'), '').trim());
      }
    }
    return out.join('\n');
  }

  static String _detectCategory(String text, String lowerName) {
    final upper = '$lowerName\n$text'.toUpperCase();
    if (RegExp(r'\b(FLIGHT|BOARDING PASS|AIRLINE|GATE|TERMINAL|INDIGO|AIR INDIA|EMIRATES|6E[-\s]?\d|AI[-\s]?\d)\b')
        .hasMatch(upper)) {
      return 'Flight';
    }
    if (RegExp(r'\b(TRAIN|TRN|COACH|BOGIE|BERTH|IRCTC|RAJDHANI|SHATABDI|PLATFORM|PF\s*\d)\b')
        .hasMatch(upper)) {
      return 'Train';
    }
    if (RegExp(r'\b(BUS|VOLVO|SLEEPER|REDBUS|BOARDING POINT|DROP POINT)\b')
        .hasMatch(upper)) {
      return 'Bus';
    }
    if (RegExp(r'\b(WIFI|WI-FI|SSID|ROUTER|HOTSPOT)\b').hasMatch(upper)) {
      return 'Wi-Fi';
    }
    if (RegExp(r'\b(MEETING|ZOOM|GOOGLE MEET|TEAMS|AGENDA|ROOM\s+[A-Z0-9-]+)\b')
        .hasMatch(upper)) {
      return 'Meeting';
    }
    return 'Document';
  }

  static String _buildTitle(String text, String category, String fileName) {
    final upper = text.toUpperCase();
    if (category == 'Flight') {
      final flt = RegExp(
        r'\b((?:[A-Z]{2}|[0-9][A-Z]|[A-Z][0-9])[-\s]?\d{2,4})\b',
      ).firstMatch(upper);
      final route =
          RegExp(r'\b([A-Z]{3})\s*(?:->|TO|-)\s*([A-Z]{3})\b').firstMatch(upper);
      if (flt != null && route != null) {
        final code = flt.group(1)!.replaceAll(RegExp(r'\s+'), '');
        return 'Flight $code ${route.group(1)}-${route.group(2)}';
      }
      if (flt != null) {
        final code = flt.group(1)!.replaceAll(RegExp(r'\s+'), '');
        return 'Flight $code';
      }
    } else if (category == 'Train') {
      final trn = RegExp(r'\b(?:TRAIN|TRN)?\s*(\d{5})\b').firstMatch(upper);
      if (trn != null) return 'Train ${trn.group(1)} Ticket';
    } else if (category == 'Bus') {
      final bus = RegExp(r'\bBUS\s*(?:NO\.?|#|:)?\s*([A-Z0-9-]{2,8})\b')
          .firstMatch(upper);
      if (bus != null) return 'Bus ${bus.group(1)} Ticket';
      return 'Bus Ticket';
    }

    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.length >= 3)
        .toList();
    if (lines.isNotEmpty) {
      final first = lines.first.replaceAll(RegExp(r'\s+'), ' ');
      return first.length <= 60 ? first : first.substring(0, 60).trimRight();
    }
    return _cleanFileName(fileName);
  }

  static String _buildConciseNotes(String text, String category) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final highSignal = <String>[];
    final signalPattern = RegExp(
      r'\b(PNR|SEAT|COACH|GATE|PLATFORM|PF|TERMINAL|BOARDING|DEP|DEPART|TIME|DATE|ROOM|ZOOM|MEET|SSID|PASS|PASSWORD|CODE|OTP|REF|CONF|FLIGHT|TRAIN|BUS)\b|\d{1,2}:\d{2}',
      caseSensitive: false,
    );

    for (final line in lines) {
      if (signalPattern.hasMatch(line) && !highSignal.contains(line)) {
        highSignal.add(line);
      }
      if (highSignal.length >= 6) break;
    }

    final chosen = highSignal.isNotEmpty ? highSignal : lines.take(6).toList();
    final joined = chosen.join('\n');
    return joined.length <= 800 ? joined : joined.substring(0, 800).trimRight();
  }

  static DateTime? _extractDateTime(String text) {
    final upper = text.toUpperCase();
    final now = DateTime.now();

    int? year;
    int? month;
    int? day;

    final isoDate = RegExp(r'\b(20\d{2})[-/](\d{1,2})[-/](\d{1,2})\b')
        .firstMatch(upper);
    final dmyText = RegExp(
      r'\b(\d{1,2})\s+(JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[A-Z]*\s*(20\d{2})?\b',
    ).firstMatch(upper);
    final dmySlash =
        RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](20\d{2})\b').firstMatch(upper);

    const months = {
      'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
      'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12,
    };

    if (isoDate != null) {
      year = int.tryParse(isoDate.group(1)!);
      month = int.tryParse(isoDate.group(2)!);
      day = int.tryParse(isoDate.group(3)!);
    } else if (dmyText != null) {
      day = int.tryParse(dmyText.group(1)!);
      month = months[dmyText.group(2)!];
      year = dmyText.group(3) != null
          ? int.tryParse(dmyText.group(3)!)
          : now.year;
    } else if (dmySlash != null) {
      day = int.tryParse(dmySlash.group(1)!);
      month = int.tryParse(dmySlash.group(2)!);
      year = int.tryParse(dmySlash.group(3)!);
    }

    int hour = 23;
    int minute = 59;
    final timeMatch = RegExp(r'\b(\d{1,2}):(\d{2})\s*(AM|PM)?\b')
        .firstMatch(upper);
    if (timeMatch != null) {
      var h = int.tryParse(timeMatch.group(1)!) ?? 9;
      final m = int.tryParse(timeMatch.group(2)!) ?? 0;
      final ampm = timeMatch.group(3);
      if (ampm == 'PM' && h < 12) h += 12;
      if (ampm == 'AM' && h == 12) h = 0;
      if (h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        hour = h;
        minute = m;
      }
    }

    if (year != null && month != null && day != null) {
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        return DateTime(year, month, day, hour, minute);
      }
    } else if (timeMatch != null) {
      return DateTime(now.year, now.month, now.day, hour, minute);
    }

    return null;
  }

  static String _cleanFileName(String name) {
    final withoutExt = name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final spaced = withoutExt.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return spaced.isEmpty ? 'Uploaded Document' : spaced;
  }
}
