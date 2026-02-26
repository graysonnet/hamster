import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/food_item.dart';
import '../services/storage_service.dart';
import '../widgets/food_item_card.dart';
import 'add_edit_food_screen.dart';

enum SortOption { urgency, expirationDate, name, category }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final StorageService _storageService = StorageService();
  List<FoodItem> _foodItems = [];
  bool _isLoading = true;
  bool _showArchived = false;
  SortOption _sortOption = SortOption.urgency;
  late TabController _tabController;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {}); // Rebuild to update FAB visibility
    });
    _loadFoodItems();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadFoodItems() async {
    setState(() => _isLoading = true);
    final items = await _storageService.loadFoodItems();
    _sortItems(items);
    setState(() {
      _foodItems = items;
      _isLoading = false;
    });
  }

  void _sortItems(List<FoodItem> items) {
    switch (_sortOption) {
      case SortOption.expirationDate:
        items.sort((a, b) {
          if (a.expirationDate == null && b.expirationDate == null) return 0;
          if (a.expirationDate == null) return 1;
          if (b.expirationDate == null) return -1;
          return a.expirationDate!.compareTo(b.expirationDate!);
        });
        break;
      case SortOption.urgency:
        items.sort((a, b) => a.urgencyScore.compareTo(b.urgencyScore));
        break;
      case SortOption.name:
        items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case SortOption.category:
        items.sort((a, b) {
          final catA = a.category ?? '';
          final catB = b.category ?? '';
          final catCompare = catA.toLowerCase().compareTo(catB.toLowerCase());
          if (catCompare != 0) return catCompare;
          // Secondary sort by name within same category
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        break;
    }
  }

  void _changeSortOption(SortOption option) {
    setState(() {
      _sortOption = option;
      _sortItems(_foodItems);
    });
  }

  Future<void> _deleteItem(FoodItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Item'),
        content: Text('Are you sure you want to delete "${item.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _storageService.deleteFoodItem(item.id);
      _loadFoodItems();
    }
  }

  void _navigateToAddEdit({FoodItem? item}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEditFoodScreen(foodItem: item),
      ),
    );
    if (result == true) {
      _loadFoodItems();
    }
  }

  Future<void> _consumeItem(FoodItem item) async {
    item.isConsumed = true;
    item.consumedDate = DateTime.now();
    await _storageService.updateFoodItem(item);
    _loadFoodItems();
  }

  Future<void> _unconsumeItem(FoodItem item) async {
    item.isConsumed = false;
    item.consumedDate = null;
    await _storageService.updateFoodItem(item);
    _loadFoodItems();
  }

  Future<void> _dropItem(FoodItem item) async {
    item.isDropped = true;
    item.droppedDate = DateTime.now();
    await _storageService.updateFoodItem(item);
    _loadFoodItems();
  }

  Future<void> _undropItem(FoodItem item) async {
    item.isDropped = false;
    item.droppedDate = null;
    await _storageService.updateFoodItem(item);
    _loadFoodItems();
  }

  Future<void> _restoreItem(FoodItem item) async {
    item.isConsumed = false;
    item.consumedDate = null;
    item.isDropped = false;
    item.droppedDate = null;
    await _storageService.updateFoodItem(item);
    _loadFoodItems();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hamster'),
        centerTitle: true,
        elevation: 0,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'generate_mock') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Generate Mock Data'),
                    content: const Text('This will replace all existing data with mock data for the past year. Continue?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Generate'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await _storageService.generateMockData();
                  _loadFoodItems();
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'generate_mock',
                child: Text('Generate Mock Data'),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.list), text: 'Items'),
            Tab(icon: Icon(Icons.bar_chart), text: 'Statistics'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildItemsTab(),
          _buildStatisticsTab(),
        ],
      ),
      floatingActionButton: _tabController.index == 0
          ? FloatingActionButton(
              onPressed: () => _navigateToAddEdit(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildItemsTab() {
    return Column(
      children: [
        _buildSortAndFilterBar(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _foodItems.isEmpty
                  ? _buildEmptyState()
                  : _buildItemsList(),
        ),
      ],
    );
  }

  Widget _buildSortAndFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.sort, size: 20),
          const SizedBox(width: 8),
          DropdownButton<SortOption>(
            value: _sortOption,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(
                value: SortOption.urgency,
                child: Text('Urgency'),
              ),
              DropdownMenuItem(
                value: SortOption.expirationDate,
                child: Text('Expiration Date'),
              ),
              DropdownMenuItem(
                value: SortOption.name,
                child: Text('Name'),
              ),
              DropdownMenuItem(
                value: SortOption.category,
                child: Text('Category'),
              ),
            ],
            onChanged: (value) {
              if (value != null) _changeSortOption(value);
            },
          ),
          const Spacer(),
          FilterChip(
            label: Text(_showArchived ? 'Hide archived' : 'Show archived'),
            selected: _showArchived,
            onSelected: (value) => setState(() => _showArchived = value),
            avatar: Icon(
              _showArchived ? Icons.visibility : Icons.visibility_off,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fastfood_outlined, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No food items yet',
            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + to add your first item',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsList() {
    return RefreshIndicator(
      onRefresh: _loadFoodItems,
      child: Builder(
        builder: (context) {
          final filteredItems = _showArchived
              ? _foodItems
              : _foodItems.where((item) => !item.isArchived).toList();
          if (filteredItems.isEmpty) {
            return ListView(
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.5,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline,
                            size: 80, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'All items done!',
                          style:
                              TextStyle(fontSize: 18, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => setState(() => _showArchived = true),
                          child: const Text('Show archived items'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: filteredItems.length,
            itemBuilder: (context, index) {
              final item = filteredItems[index];
              DismissDirection swipeDirection;
              if (_showArchived && item.isArchived) {
                // Archived items can be restored by swiping right
                swipeDirection = DismissDirection.startToEnd;
              } else if (item.isArchived) {
                swipeDirection = DismissDirection.none;
              } else {
                // Active items: swipe left to drop, swipe right to consume
                swipeDirection = DismissDirection.horizontal;
              }
              return Dismissible(
                key: Key(item.id),
                direction: swipeDirection,
                background: Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: item.isArchived ? Colors.blue : Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 24),
                  child: Row(
                    children: [
                      Icon(
                        item.isArchived ? Icons.refresh : Icons.delete_outline,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.isArchived ? 'Restore' : 'Drop',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                secondaryBackground: Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Consumed',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.check, color: Colors.white),
                    ],
                  ),
                ),
                confirmDismiss: (direction) async {
                  if (direction == DismissDirection.startToEnd) {
                    if (item.isArchived) {
                      await _restoreItem(item);
                    } else {
                      await _dropItem(item);
                    }
                  } else if (direction == DismissDirection.endToStart) {
                    await _consumeItem(item);
                  }
                  return false;
                },
                child: FoodItemCard(
                  item: item,
                  onTap: () => _navigateToAddEdit(item: item),
                  onDelete: () => _deleteItem(item),
                  onToggleConsumed: () => _consumeItem(item),
                  onLongPress: () => _deleteItem(item),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStatisticsTab() {
    final monthFormat = DateFormat('MMMM yyyy');
    final stats = _calculateMonthlyStats(_selectedMonth);
    final prevMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    final prevStats = _calculateMonthlyStats(prevMonth);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Month selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _selectedMonth = DateTime(
                        _selectedMonth.year, _selectedMonth.month - 1);
                  });
                },
              ),
              Text(
                monthFormat.format(_selectedMonth),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _selectedMonth.isBefore(DateTime(
                        DateTime.now().year, DateTime.now().month))
                    ? () {
                        setState(() {
                          _selectedMonth = DateTime(
                              _selectedMonth.year, _selectedMonth.month + 1);
                        });
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Summary cards
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Consumed',
                  value: stats.consumed.toString(),
                  icon: Icons.check_circle,
                  color: Colors.green,
                  change: stats.consumed - prevStats.consumed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  title: 'Dropped',
                  value: stats.dropped.toString(),
                  icon: Icons.delete_outline,
                  color: Colors.red,
                  change: stats.dropped - prevStats.dropped,
                  invertChange: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  title: 'Waste Rate',
                  value: '${stats.wasteRate.toStringAsFixed(1)}%',
                  icon: Icons.delete_outline,
                  color: Colors.orange,
                  changeValue: stats.wasteRate - prevStats.wasteRate,
                  invertChange: true,
                  isPercentage: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  title: 'Total Items',
                  value: stats.total.toString(),
                  icon: Icons.inventory_2,
                  color: Colors.blue,
                  change: stats.total - prevStats.total,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Waste Rate Trend Chart
          Text(
            'Waste Rate Trend (12 months)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: _buildWasteRateChart(),
          ),
          const SizedBox(height: 24),

          // Category Usage Chart
          Text(
            'Category Usage (12 months)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 250,
            child: _buildCategoryUsageChart(),
          ),
          const SizedBox(height: 8),
          _buildCategoryLegend(),
        ],
      ),
    );
  }

  List<_MonthlyStats> _getLast12MonthsStats() {
    final now = DateTime.now();
    final stats = <_MonthlyStats>[];
    for (int i = 11; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i, 1);
      stats.add(_calculateMonthlyStats(month));
    }
    return stats;
  }

  Map<String, List<int>> _getCategoryUsageLast12Months() {
    final now = DateTime.now();
    final categoryData = <String, List<int>>{};
    final categories = ['Dairy', 'Meat', 'Vegetables', 'Fruits', 'Grains',
                        'Snacks', 'Beverages', 'Frozen', 'Canned', 'Other'];

    for (final cat in categories) {
      categoryData[cat] = [];
    }

    for (int i = 11; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i, 1);
      final stats = _calculateMonthlyStats(month);

      for (final cat in categories) {
        final catStats = stats.byCategory[cat];
        final total = catStats != null
            ? (catStats['consumed'] ?? 0) + (catStats['dropped'] ?? 0)
            : 0;
        categoryData[cat]!.add(total);
      }
    }

    return categoryData;
  }

  Widget _buildWasteRateChart() {
    final stats = _getLast12MonthsStats();
    final now = DateTime.now();

    final spots = <FlSpot>[];
    for (int i = 0; i < stats.length; i++) {
      spots.add(FlSpot(i.toDouble(), stats[i].wasteRate));
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 20,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.2),
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${value.toInt()}%',
                  style: TextStyle(color: Colors.grey[600], fontSize: 10),
                );
              },
              interval: 20,
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final monthIndex = value.toInt();
                if (monthIndex < 0 || monthIndex >= 12) return const SizedBox();
                final month = DateTime(now.year, now.month - 11 + monthIndex, 1);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    DateFormat('MMM').format(month),
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                );
              },
              interval: 2,
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        minX: 0,
        maxX: 11,
        minY: 0,
        maxY: 100,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.orange,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: Colors.orange,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.orange.withOpacity(0.1),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final monthIndex = spot.x.toInt();
                final month = DateTime(now.year, now.month - 11 + monthIndex, 1);
                return LineTooltipItem(
                  '${DateFormat('MMM yyyy').format(month)}\n${spot.y.toStringAsFixed(1)}%',
                  const TextStyle(color: Colors.white, fontSize: 12),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  static const _categoryColors = {
    'Dairy': Colors.blue,
    'Meat': Colors.red,
    'Vegetables': Colors.green,
    'Fruits': Colors.orange,
    'Grains': Colors.brown,
    'Snacks': Colors.purple,
    'Beverages': Colors.cyan,
    'Frozen': Colors.indigo,
    'Canned': Colors.teal,
    'Other': Colors.grey,
  };

  Widget _buildCategoryUsageChart() {
    final categoryData = _getCategoryUsageLast12Months();
    final now = DateTime.now();

    // Find max value for Y axis
    int maxValue = 1;
    for (final data in categoryData.values) {
      for (final value in data) {
        if (value > maxValue) maxValue = value;
      }
    }
    final yMax = ((maxValue / 5).ceil() * 5).toDouble();

    final lineBars = <LineChartBarData>[];
    for (final entry in categoryData.entries) {
      final hasData = entry.value.any((v) => v > 0);
      if (!hasData) continue;

      final spots = <FlSpot>[];
      for (int i = 0; i < entry.value.length; i++) {
        spots.add(FlSpot(i.toDouble(), entry.value[i].toDouble()));
      }

      lineBars.add(LineChartBarData(
        spots: spots,
        isCurved: true,
        color: _categoryColors[entry.key] ?? Colors.grey,
        barWidth: 2,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
      ));
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yMax > 0 ? yMax / 5 : 1,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.2),
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: TextStyle(color: Colors.grey[600], fontSize: 10),
                );
              },
              interval: yMax > 0 ? yMax / 5 : 1,
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final monthIndex = value.toInt();
                if (monthIndex < 0 || monthIndex >= 12) return const SizedBox();
                final month = DateTime(now.year, now.month - 11 + monthIndex, 1);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    DateFormat('MMM').format(month),
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                );
              },
              interval: 2,
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        minX: 0,
        maxX: 11,
        minY: 0,
        maxY: yMax > 0 ? yMax : 10,
        lineBarsData: lineBars,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final monthIndex = spot.x.toInt();
                final month = DateTime(now.year, now.month - 11 + monthIndex, 1);
                // Find the category for this line
                final lineIndex = touchedSpots.indexOf(spot);
                final categories = categoryData.keys.where((k) =>
                    categoryData[k]!.any((v) => v > 0)).toList();
                final category = lineIndex < categories.length
                    ? categories[lineIndex]
                    : '';
                return LineTooltipItem(
                  '$category\n${spot.y.toInt()} items',
                  TextStyle(
                    color: _categoryColors[category] ?? Colors.white,
                    fontSize: 12,
                  ),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryLegend() {
    final categoryData = _getCategoryUsageLast12Months();
    final activeCategories = categoryData.entries
        .where((e) => e.value.any((v) => v > 0))
        .map((e) => e.key)
        .toList();

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: activeCategories.map((category) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: _categoryColors[category],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              category,
              style: TextStyle(fontSize: 12, color: Colors.grey[700]),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    int? change,
    double? changeValue,
    bool invertChange = false,
    bool isPercentage = false,
  }) {
    final displayChange = change ?? changeValue?.toInt() ?? 0;
    final isPositive = invertChange ? displayChange < 0 : displayChange > 0;
    final isNegative = invertChange ? displayChange > 0 : displayChange < 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (displayChange != 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    isPositive
                        ? Icons.trending_up
                        : isNegative
                            ? Icons.trending_down
                            : Icons.trending_flat,
                    size: 16,
                    color: isPositive
                        ? Colors.green
                        : isNegative
                            ? Colors.red
                            : Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isPercentage
                        ? '${changeValue!.abs().toStringAsFixed(1)}%'
                        : '${displayChange.abs()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isPositive
                          ? Colors.green
                          : isNegative
                              ? Colors.red
                              : Colors.grey,
                    ),
                  ),
                  Text(
                    ' vs last month',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  _MonthlyStats _calculateMonthlyStats(DateTime month) {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    int consumed = 0;
    int dropped = 0;
    Map<String, Map<String, int>> byCategory = {};

    for (final item in _foodItems) {
      // Count consumed items
      if (item.isConsumed &&
          item.consumedDate != null &&
          item.consumedDate!.isAfter(startOfMonth) &&
          item.consumedDate!.isBefore(endOfMonth.add(const Duration(days: 1)))) {
        consumed++;

        final cat = item.category ?? '';
        byCategory.putIfAbsent(cat, () => {'consumed': 0, 'dropped': 0});
        byCategory[cat]!['consumed'] = byCategory[cat]!['consumed']! + 1;
      }

      // Count dropped items
      if (item.isDropped &&
          item.droppedDate != null &&
          item.droppedDate!.isAfter(startOfMonth) &&
          item.droppedDate!.isBefore(endOfMonth.add(const Duration(days: 1)))) {
        dropped++;

        final cat = item.category ?? '';
        byCategory.putIfAbsent(cat, () => {'consumed': 0, 'dropped': 0});
        byCategory[cat]!['dropped'] = byCategory[cat]!['dropped']! + 1;
      }
    }

    final total = consumed + dropped;
    final wasteRate = total > 0 ? (dropped / total) * 100 : 0.0;

    return _MonthlyStats(
      consumed: consumed,
      dropped: dropped,
      total: total,
      wasteRate: wasteRate,
      byCategory: byCategory,
    );
  }
}

class _MonthlyStats {
  final int consumed;
  final int dropped;
  final int total;
  final double wasteRate;
  final Map<String, Map<String, int>> byCategory;

  _MonthlyStats({
    required this.consumed,
    required this.dropped,
    required this.total,
    required this.wasteRate,
    required this.byCategory,
  });
}
