import 'dart:convert';
import 'dart:typed_data';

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
    final parts = <String>[];

    // Extract PDF text literal strings inside (...) before Tj/TJ operators
    final tjPattern = RegExp(r'\(([^()\\]{2,120})\)');
    for (final match in tjPattern.allMatches(raw)) {
      final candidate = match.group(1)!.trim();
      if (_isUsefulPdfToken(candidate)) {
        parts.add(candidate);
      }
    }

    if (parts.isNotEmpty) {
      return parts.join('\n');
    }

    // Fallback: scan printable ASCII runs of >= 4 chars
    final asciiRuns = RegExp(r'[A-Za-z0-9][A-Za-z0-9 :.,/@\-_#]{3,}');
    for (final match in asciiRuns.allMatches(raw)) {
      final candidate = match.group(0)!.trim();
      if (_isUsefulPdfToken(candidate)) {
        parts.add(candidate);
      }
      if (parts.length >= 60) break;
    }
    return parts.join('\n');
  }

  static bool _isUsefulPdfToken(String s) {
    if (s.length < 3) return false;
    if (s.startsWith('/') ||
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
      final flt = RegExp(r'\b([A-Z0-9]{2}[-\s]?\d{2,4})\b').firstMatch(upper);
      final route =
          RegExp(r'\b([A-Z]{3})\s*(?:->|TO|-)\s*([A-Z]{3})\b').firstMatch(upper);
      if (flt != null && route != null) {
        return 'Flight ${flt.group(1)} ${route.group(1)}-${route.group(2)}';
      }
      if (flt != null) return 'Flight ${flt.group(1)}';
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
