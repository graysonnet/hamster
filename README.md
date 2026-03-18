# Hamster

A Flutter app for tracking food purchases and expiration dates. Helps reduce food waste by keeping your grocery inventory visible and organized.

## Features

- **Food Inventory Tracking** -- Add items with purchase and expiration dates across 10 categories (Dairy, Meat, Vegetables, Fruits, Grains, Snacks, Beverages, Frozen, Canned, Other)
- **OCR Date Scanning** -- Scan expiration/production dates from package labels using your camera or photo gallery (Google MLKit)
- **Smart Urgency Sorting** -- Items automatically sorted by expiration urgency so you use what's expiring first
- **Swipe Actions** -- Swipe left to mark consumed, swipe right to drop/discard
- **Statistics & Analytics** -- Monthly consumption vs waste metrics, waste rate trends, and category usage charts
- **Quick Expiration Presets** -- Set common expiration timeframes with one tap (3 days, 1 week, 2 weeks, 1 month, etc.)
- **Archive** -- View history of consumed and dropped items

## Tech Stack

- Flutter / Dart
- SharedPreferences (local storage)
- Google MLKit Text Recognition (OCR)
- fl_chart (data visualization)
- Material Design 3

## Getting Started

### Prerequisites

- Flutter SDK
- Android Studio or Xcode (for mobile)
- Visual Studio with C++ desktop workload (for Windows)

### Run

```bash
flutter pub get
flutter run
```

## Project Structure

```
lib/
├── main.dart                        # App entry point
├── models/
│   └── food_item.dart               # FoodItem data model
├── screens/
│   ├── home_screen.dart             # Main screen (items list + statistics)
│   └── add_edit_food_screen.dart    # Add/Edit form with OCR scanning
├── services/
│   ├── storage_service.dart         # Data persistence
│   └── ocr_service.dart             # OCR date extraction
└── widgets/
    └── food_item_card.dart          # Food item card widget
```
