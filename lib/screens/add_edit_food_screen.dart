import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../models/food_item.dart';
import '../services/storage_service.dart';
import '../services/ocr_service.dart';

class AddEditFoodScreen extends StatefulWidget {
  final FoodItem? foodItem;

  const AddEditFoodScreen({super.key, this.foodItem});

  @override
  State<AddEditFoodScreen> createState() => _AddEditFoodScreenState();
}

class _AddEditFoodScreenState extends State<AddEditFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  final _storageService = StorageService();
  final _ocrService = OcrService();
  final _imagePicker = ImagePicker();

  DateTime _purchaseDate = DateTime.now();
  DateTime? _expirationDate;
  String? _selectedCategory;
  bool _isScanning = false;
  Timer? _debounceTimer;
  String? _itemId;

  final List<String> _categories = [
    'Dairy',
    'Meat',
    'Vegetables',
    'Fruits',
    'Grains',
    'Snacks',
    'Beverages',
    'Frozen',
    'Canned',
    'Other',
  ];

  bool get _isEditing => widget.foodItem != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _itemId = widget.foodItem!.id;
      _nameController.text = widget.foodItem!.name;
      _purchaseDate = widget.foodItem!.purchaseDate;
      _expirationDate = widget.foodItem!.expirationDate;
      _selectedCategory = widget.foodItem!.category;
      _notesController.text = widget.foodItem!.notes ?? '';
    } else {
      _itemId = DateTime.now().millisecondsSinceEpoch.toString();
    }
    _nameController.addListener(_onFieldChanged);
    _notesController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _nameController.removeListener(_onFieldChanged);
    _notesController.removeListener(_onFieldChanged);
    _nameController.dispose();
    _notesController.dispose();
    _ocrService.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _autoSave();
    });
  }

  Future<void> _autoSave() async {
    if (_nameController.text.trim().isEmpty) return;

    final item = FoodItem(
      id: _itemId!,
      name: _nameController.text.trim(),
      purchaseDate: _purchaseDate,
      expirationDate: _expirationDate,
      category: _selectedCategory,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );

    if (_isEditing) {
      await _storageService.updateFoodItem(item);
    } else {
      await _storageService.addFoodItem(item);
    }
  }

  Future<void> _selectDate(BuildContext context, bool isPurchaseDate) async {
    final initialDate = isPurchaseDate
        ? _purchaseDate
        : (_expirationDate ?? DateTime.now().add(const Duration(days: 7)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );

    if (picked != null) {
      setState(() {
        if (isPurchaseDate) {
          _purchaseDate = picked;
        } else {
          _expirationDate = picked;
        }
      });
      _scheduleAutoSave();
    }
  }

  void _setQuickExpiration(int days) {
    setState(() {
      _expirationDate = DateTime.now().add(Duration(days: days));
    });
    _scheduleAutoSave();
  }

  Widget _buildQuickExpirationChip(String label, int days) {
    final targetDate = DateTime.now().add(Duration(days: days));
    final isSelected = _expirationDate != null &&
        _expirationDate!.year == targetDate.year &&
        _expirationDate!.month == targetDate.month &&
        _expirationDate!.day == targetDate.day;

    return ActionChip(
      label: Text(label),
      backgroundColor: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
      onPressed: () => _setQuickExpiration(days),
    );
  }

  Future<void> _scanDate() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
      );

      if (image == null) return;

      setState(() => _isScanning = true);

      final result = await _ocrService.scanImageForDates(image.path);

      setState(() => _isScanning = false);

      if (!mounted) return;

      if (result.expirationDate == null && result.productionDate == null) {
        _showScanResultDialog(
          'No Dates Found',
          'Could not find any dates in the image.\n\nRecognized text:\n${result.rawText.isEmpty ? "(none)" : result.rawText}',
          null,
        );
        return;
      }

      _showScanResultDialog(
        'Dates Found',
        _buildResultMessage(result),
        result,
      );
    } catch (e) {
      setState(() => _isScanning = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error scanning image: $e')),
        );
      }
    }
  }

  String _buildResultMessage(DateScanResult result) {
    final dateFormat = DateFormat('MMM dd, yyyy');
    final buffer = StringBuffer();

    if (result.expirationDate != null) {
      buffer.writeln('Expiration: ${dateFormat.format(result.expirationDate!)}');
    }
    if (result.productionDate != null) {
      buffer.writeln('Production: ${dateFormat.format(result.productionDate!)}');
    }

    return buffer.toString().trim();
  }

  void _showScanResultDialog(String title, String message, DateScanResult? result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          if (result != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  if (result.expirationDate != null) {
                    _expirationDate = result.expirationDate;
                  }
                  if (result.productionDate != null) {
                    _purchaseDate = result.productionDate!;
                  }
                });
                _scheduleAutoSave();
              },
              child: const Text('Apply'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Item' : 'Add Item'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, true),
        ),
      ),
      body: Stack(
        children: [
          Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // OCR Scan Button
                OutlinedButton.icon(
                  onPressed: _isScanning ? null : _scanDate,
                  icon: const Icon(Icons.document_scanner),
                  label: const Text('Scan Date from Image'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Food Name',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.fastfood_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a food name';
                    }
                    return null;
                  },
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.shopping_cart_outlined),
                  title: const Text('Purchase Date'),
                  subtitle: Text(dateFormat.format(_purchaseDate)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.grey[300]!),
                  ),
                  onTap: () => _selectDate(context, true),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Expiration Date'),
                  subtitle: Text(_expirationDate != null
                      ? dateFormat.format(_expirationDate!)
                      : 'Not set'),
                  trailing: _expirationDate != null
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            setState(() => _expirationDate = null);
                            _scheduleAutoSave();
                          },
                        )
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.grey[300]!),
                  ),
                  onTap: () => _selectDate(context, false),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildQuickExpirationChip('3 days', 3),
                    _buildQuickExpirationChip('1 week', 7),
                    _buildQuickExpirationChip('2 weeks', 14),
                    _buildQuickExpirationChip('1 month', 30),
                    _buildQuickExpirationChip('3 months', 90),
                    _buildQuickExpirationChip('6 months', 180),
                    _buildQuickExpirationChip('1 year', 365),
                  ],
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: _categories.map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedCategory = value);
                    _scheduleAutoSave();
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ],
            ),
          ),
          if (_isScanning)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Scanning for dates...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
