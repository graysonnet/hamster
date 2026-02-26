import 'dart:convert';

class FoodItem {
  final String id;
  String name;
  DateTime purchaseDate;
  DateTime? expirationDate;
  String? category;
  String? notes;
  bool isConsumed;
  DateTime? consumedDate;
  bool isDropped;
  DateTime? droppedDate;

  FoodItem({
    required this.id,
    required this.name,
    required this.purchaseDate,
    this.expirationDate,
    this.category,
    this.notes,
    this.isConsumed = false,
    this.consumedDate,
    this.isDropped = false,
    this.droppedDate,
  });

  /// Item is hidden from main list if consumed or dropped
  bool get isArchived => isConsumed || isDropped;

  bool get isExpired {
    if (expirationDate == null) return false;
    return DateTime.now().isAfter(expirationDate!);
  }

  bool get isExpiringSoon {
    if (expirationDate == null) return false;
    final daysUntilExpiration = expirationDate!.difference(DateTime.now()).inDays;
    return daysUntilExpiration >= 0 && daysUntilExpiration <= 3;
  }

  int? get daysUntilExpiration {
    if (expirationDate == null) return null;
    return expirationDate!.difference(DateTime.now()).inDays;
  }

  /// Returns urgency score for sorting (lower = more urgent)
  /// Expired items: -1000 + days expired (most urgent)
  /// Expiring soon (0-3 days): 0-3
  /// Normal items: days until expiration
  /// No expiration date: 10000 (least urgent)
  int get urgencyScore {
    if (expirationDate == null) return 10000;
    final days = expirationDate!.difference(DateTime.now()).inDays;
    if (days < 0) return -1000 + days; // Expired items are most urgent
    return days;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'purchaseDate': purchaseDate.toIso8601String(),
      'expirationDate': expirationDate?.toIso8601String(),
      'category': category,
      'notes': notes,
      'isConsumed': isConsumed,
      'consumedDate': consumedDate?.toIso8601String(),
      'isDropped': isDropped,
      'droppedDate': droppedDate?.toIso8601String(),
    };
  }

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    return FoodItem(
      id: json['id'],
      name: json['name'],
      purchaseDate: DateTime.parse(json['purchaseDate']),
      expirationDate: json['expirationDate'] != null
          ? DateTime.parse(json['expirationDate'])
          : null,
      category: json['category'],
      notes: json['notes'],
      isConsumed: json['isConsumed'] ?? false,
      consumedDate: json['consumedDate'] != null
          ? DateTime.parse(json['consumedDate'])
          : null,
      isDropped: json['isDropped'] ?? false,
      droppedDate: json['droppedDate'] != null
          ? DateTime.parse(json['droppedDate'])
          : null,
    );
  }

  static String encode(List<FoodItem> items) {
    return json.encode(items.map((item) => item.toJson()).toList());
  }

  static List<FoodItem> decode(String jsonString) {
    final List<dynamic> jsonList = json.decode(jsonString);
    return jsonList.map((json) => FoodItem.fromJson(json)).toList();
  }
}
