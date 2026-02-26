import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_item.dart';

class StorageService {
  static const String _foodItemsKey = 'food_items';

  Future<List<FoodItem>> loadFoodItems() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_foodItemsKey);
    if (jsonString == null || jsonString.isEmpty) {
      return [];
    }
    return FoodItem.decode(jsonString);
  }

  Future<void> saveFoodItems(List<FoodItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = FoodItem.encode(items);
    await prefs.setString(_foodItemsKey, jsonString);
  }

  Future<void> addFoodItem(FoodItem item) async {
    final items = await loadFoodItems();
    items.add(item);
    await saveFoodItems(items);
  }

  Future<void> updateFoodItem(FoodItem updatedItem) async {
    final items = await loadFoodItems();
    final index = items.indexWhere((item) => item.id == updatedItem.id);
    if (index != -1) {
      items[index] = updatedItem;
      await saveFoodItems(items);
    } else {
      // Item doesn't exist yet, add it
      items.add(updatedItem);
      await saveFoodItems(items);
    }
  }

  Future<void> deleteFoodItem(String id) async {
    final items = await loadFoodItems();
    items.removeWhere((item) => item.id == id);
    await saveFoodItems(items);
  }

  Future<void> generateMockData() async {
    final random = Random();
    final now = DateTime.now();
    final items = <FoodItem>[];

    final foodsByCategory = {
      'Dairy': ['Milk', 'Yogurt', 'Cheese', 'Butter', 'Cream', 'Cottage Cheese', 'Sour Cream'],
      'Meat': ['Chicken Breast', 'Ground Beef', 'Pork Chops', 'Bacon', 'Sausages', 'Turkey', 'Steak'],
      'Vegetables': ['Carrots', 'Broccoli', 'Spinach', 'Tomatoes', 'Lettuce', 'Peppers', 'Onions', 'Celery'],
      'Fruits': ['Apples', 'Bananas', 'Oranges', 'Strawberries', 'Grapes', 'Blueberries', 'Lemons'],
      'Grains': ['Bread', 'Rice', 'Pasta', 'Oatmeal', 'Cereal', 'Flour', 'Tortillas'],
      'Snacks': ['Chips', 'Crackers', 'Cookies', 'Nuts', 'Popcorn', 'Granola Bars', 'Pretzels'],
      'Beverages': ['Orange Juice', 'Apple Juice', 'Soda', 'Sparkling Water', 'Almond Milk', 'Iced Tea'],
      'Frozen': ['Ice Cream', 'Frozen Pizza', 'Frozen Vegetables', 'Frozen Berries', 'Fish Sticks', 'Frozen Waffles'],
      'Canned': ['Canned Beans', 'Canned Tomatoes', 'Canned Corn', 'Canned Tuna', 'Canned Soup', 'Canned Peaches'],
      'Other': ['Eggs', 'Tofu', 'Hummus', 'Salsa', 'Mayonnaise', 'Ketchup', 'Mustard'],
    };

    final shelfLifeByCategory = {
      'Dairy': [7, 14, 21],
      'Meat': [3, 5, 7],
      'Vegetables': [5, 7, 10, 14],
      'Fruits': [5, 7, 10],
      'Grains': [14, 30, 60, 90],
      'Snacks': [30, 60, 90, 180],
      'Beverages': [14, 30, 60],
      'Frozen': [90, 180, 365],
      'Canned': [180, 365, 730],
      'Other': [14, 30, 60],
    };

    // Generate items over the past 12 months
    for (int monthsAgo = 12; monthsAgo >= 0; monthsAgo--) {
      final monthStart = DateTime(now.year, now.month - monthsAgo, 1);
      final itemsThisMonth = 8 + random.nextInt(12); // 8-20 items per month

      for (int i = 0; i < itemsThisMonth; i++) {
        final category = foodsByCategory.keys.elementAt(random.nextInt(foodsByCategory.length));
        final foods = foodsByCategory[category]!;
        final food = foods[random.nextInt(foods.length)];
        final shelfLifeOptions = shelfLifeByCategory[category]!;
        final shelfLife = shelfLifeOptions[random.nextInt(shelfLifeOptions.length)];

        final purchaseDay = 1 + random.nextInt(28);
        final purchaseDate = DateTime(monthStart.year, monthStart.month, purchaseDay);
        final expirationDate = purchaseDate.add(Duration(days: shelfLife));

        final id = '${purchaseDate.millisecondsSinceEpoch}_$i';

        // Determine item fate
        bool isConsumed = false;
        bool isDropped = false;
        DateTime? consumedDate;
        DateTime? droppedDate;

        if (expirationDate.isBefore(now)) {
          // Item has expired - decide if consumed, dropped, or still sitting
          final fate = random.nextDouble();
          if (fate < 0.7) {
            // 70% consumed before expiration
            isConsumed = true;
            final daysBeforeExpiry = random.nextInt(shelfLife);
            consumedDate = purchaseDate.add(Duration(days: daysBeforeExpiry));
            if (consumedDate.isAfter(now)) consumedDate = now.subtract(Duration(days: random.nextInt(7)));
          } else if (fate < 0.9) {
            // 20% dropped after expiration
            isDropped = true;
            final daysAfterExpiry = 1 + random.nextInt(7);
            droppedDate = expirationDate.add(Duration(days: daysAfterExpiry));
            if (droppedDate.isAfter(now)) droppedDate = now.subtract(Duration(days: random.nextInt(3)));
          }
          // 10% still sitting expired (not consumed, not dropped)
        } else if (purchaseDate.isBefore(now.subtract(const Duration(days: 3)))) {
          // Recent items that haven't expired yet - some consumed
          if (random.nextDouble() < 0.4) {
            isConsumed = true;
            final daysSincePurchase = now.difference(purchaseDate).inDays;
            if (daysSincePurchase > 1) {
              consumedDate = purchaseDate.add(Duration(days: 1 + random.nextInt(daysSincePurchase)));
            } else {
              consumedDate = now;
            }
          }
        }

        items.add(FoodItem(
          id: id,
          name: food,
          purchaseDate: purchaseDate,
          expirationDate: expirationDate,
          category: category,
          notes: random.nextDouble() < 0.1 ? 'Bought on sale' : null,
          isConsumed: isConsumed,
          consumedDate: consumedDate,
          isDropped: isDropped,
          droppedDate: droppedDate,
        ));
      }
    }

    // Add a few active items for current use
    final activeItems = [
      ('Milk', 'Dairy', 7),
      ('Chicken Breast', 'Meat', 4),
      ('Bananas', 'Fruits', 5),
      ('Bread', 'Grains', 7),
      ('Eggs', 'Other', 21),
      ('Yogurt', 'Dairy', 14),
      ('Spinach', 'Vegetables', 5),
      ('Cheese', 'Dairy', 30),
    ];

    for (int i = 0; i < activeItems.length; i++) {
      final (name, category, shelfLife) = activeItems[i];
      final purchaseDate = now.subtract(Duration(days: random.nextInt(3)));
      items.add(FoodItem(
        id: 'active_$i',
        name: name,
        purchaseDate: purchaseDate,
        expirationDate: purchaseDate.add(Duration(days: shelfLife)),
        category: category,
      ));
    }

    await saveFoodItems(items);
  }
}
