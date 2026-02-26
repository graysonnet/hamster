import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class DateScanResult {
  final DateTime? expirationDate;
  final DateTime? productionDate;
  final String rawText;

  DateScanResult({
    this.expirationDate,
    this.productionDate,
    required this.rawText,
  });
}

class OcrService {
  final TextRecognizer _textRecognizer = TextRecognizer();

  Future<DateScanResult> scanImageForDates(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizedText = await _textRecognizer.processImage(inputImage);

    final rawText = recognizedText.text;
    DateTime? expirationDate;
    DateTime? productionDate;

    // Extract all dates from the text
    final dates = _extractDates(rawText);

    // Try to identify which date is expiration vs production
    final lowerText = rawText.toLowerCase();

    for (final date in dates) {
      // Check context around the date for expiration keywords
      if (_isExpirationDate(lowerText, date)) {
        expirationDate ??= date;
      } else if (_isProductionDate(lowerText, date)) {
        productionDate ??= date;
      }
    }

    // If we couldn't determine context, assume the later date is expiration
    if (expirationDate == null && productionDate == null && dates.isNotEmpty) {
      dates.sort();
      if (dates.length >= 2) {
        productionDate = dates.first;
        expirationDate = dates.last;
      } else {
        // Single date - assume expiration
        expirationDate = dates.first;
      }
    }

    return DateScanResult(
      expirationDate: expirationDate,
      productionDate: productionDate,
      rawText: rawText,
    );
  }

  List<DateTime> _extractDates(String text) {
    final dates = <DateTime>[];
    final now = DateTime.now();

    // Common date patterns
    final patterns = [
      // DD/MM/YYYY or DD-MM-YYYY or DD.MM.YYYY
      RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})'),
      // YYYY/MM/DD or YYYY-MM-DD
      RegExp(r'(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})'),
      // DD/MM/YY or DD-MM-YY or DD.MM.YY
      RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2})(?!\d)'),
      // DDMMYYYY or DDMMYY (no separator)
      RegExp(r'(?<!\d)(\d{2})(\d{2})(\d{4})(?!\d)'),
      RegExp(r'(?<!\d)(\d{2})(\d{2})(\d{2})(?!\d)'),
      // Month name formats: DD MMM YYYY, MMM DD YYYY
      RegExp(r'(\d{1,2})\s*(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*(\d{2,4})', caseSensitive: false),
      RegExp(r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s*(\d{1,2})[,\s]+(\d{2,4})', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final matches = pattern.allMatches(text);
      for (final match in matches) {
        final date = _parseMatch(match, pattern, now.year);
        if (date != null && _isValidDate(date)) {
          dates.add(date);
        }
      }
    }

    return dates;
  }

  DateTime? _parseMatch(RegExpMatch match, RegExp pattern, int currentYear) {
    try {
      final patternStr = pattern.pattern;

      // Month name patterns
      if (patternStr.contains('jan|feb')) {
        return _parseMonthNameDate(match);
      }

      final g1 = int.parse(match.group(1)!);
      final g2 = int.parse(match.group(2)!);
      final g3 = int.parse(match.group(3)!);

      int day, month, year;

      // YYYY first pattern
      if (patternStr.startsWith(r'(\d{4})')) {
        year = g1;
        month = g2;
        day = g3;
      } else {
        // DD/MM/YYYY or DD/MM/YY
        day = g1;
        month = g2;
        year = g3;

        // Handle 2-digit year
        if (year < 100) {
          year += year < 50 ? 2000 : 1900;
        }
      }

      return DateTime(year, month, day);
    } catch (e) {
      return null;
    }
  }

  DateTime? _parseMonthNameDate(RegExpMatch match) {
    try {
      final months = {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
        'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
      };

      final groups = [match.group(1)!, match.group(2)!, match.group(3)!];
      int? day, month, year;

      for (final g in groups) {
        final lower = g.toLowerCase();
        if (months.containsKey(lower.substring(0, 3))) {
          month = months[lower.substring(0, 3)];
        } else {
          final num = int.tryParse(g);
          if (num != null) {
            if (num > 31) {
              year = num < 100 ? (num < 50 ? 2000 + num : 1900 + num) : num;
            } else {
              day = num;
            }
          }
        }
      }

      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  bool _isValidDate(DateTime date) {
    final now = DateTime.now();
    // Date should be within reasonable range (not too far in past or future)
    return date.isAfter(DateTime(now.year - 5)) &&
        date.isBefore(DateTime(now.year + 10));
  }

  bool _isExpirationDate(String text, DateTime date) {
    final expirationKeywords = [
      'exp', 'expiry', 'expiration', 'expires', 'best before', 'best by',
      'use by', 'use before', 'bb', 'ebb', 'sell by', 'до', '有效期',
    ];
    return _hasNearbyKeyword(text, date, expirationKeywords);
  }

  bool _isProductionDate(String text, DateTime date) {
    final productionKeywords = [
      'prod', 'production', 'manufactured', 'mfg', 'mfd', 'made',
      'pack', 'packed', '生产日期', '製造',
    ];
    return _hasNearbyKeyword(text, date, productionKeywords);
  }

  bool _hasNearbyKeyword(String text, DateTime date, List<String> keywords) {
    // Simple heuristic: check if any keyword exists in the text
    for (final keyword in keywords) {
      if (text.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  void dispose() {
    _textRecognizer.close();
  }
}
