import 'package:flutter/material.dart';
import '../models/timber_type_model.dart';
import '../models/pricing_category_model.dart';
import '../services/timber_type_service.dart';
import 'timber_type_form_screen.dart';
import 'price_rules_screen.dart';

class ManageTimberTypesScreen extends StatefulWidget {
  const ManageTimberTypesScreen({super.key});

  @override
  State<ManageTimberTypesScreen> createState() =>
      _ManageTimberTypesScreenState();
}

class _ManageTimberTypesScreenState extends State<ManageTimberTypesScreen> {
  final TimberTypeService _timberTypeService = TimberTypeService();
  List<PricingCategoryModel> _categories = [];
  bool _isLoadingCategories = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    print('=== Loading categories ===');
    setState(() => _isLoadingCategories = true);

    final categories = await _timberTypeService.getPricingCategories();
    print('Categories loaded: ${categories.length}');
    print('Category names: ${categories.map((c) => c.name).toList()}');

    setState(() {
      _categories = categories;
    });

    // Initialize default categories if none exist
    if (_categories.isEmpty) {
      print('Categories empty, initializing defaults...');
      await _timberTypeService.initializeDefaultCategories();
      final refreshed = await _timberTypeService.getPricingCategories();
      print('After init: ${refreshed.length} categories');
      setState(() {
        _categories = refreshed;
      });
    }

    setState(() => _isLoadingCategories = false);
    print('Categories loading complete. Final count: ${_categories.length}');
  }

  String _getCategoryName(String categoryId) {
    final category = _categories.firstWhere(
      (c) => c.categoryId == categoryId,
      orElse: () => PricingCategoryModel.defaultCategories.first,
    );
    return category.name;
  }

  Color _getCategoryColor(String categoryId) {
    if (categoryId.contains('a')) return Colors.blue;
    if (categoryId.contains('b')) return Colors.green;
    if (categoryId.contains('c')) return Colors.orange;
    return Colors.grey;
  }

  Future<void> _deleteTimberType(TimberTypeModel timberType) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Timber Type'),
        content: Text(
          'Are you sure you want to delete "${timberType.name}"? This will hide it from future loads.',
        ),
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
      try {
        await _timberTypeService.deleteTimberType(timberType.timberTypeId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${timberType.name} deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting timber type: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Timber Types'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: StreamBuilder<List<TimberTypeModel>>(
        stream: _timberTypeService.getActiveTimberTypes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error, size: 64, color: Colors.red.shade300),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                ],
              ),
            );
          }

          final timberTypes = snapshot.data ?? [];

          if (timberTypes.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.category_outlined,
                    size: 80,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Timber Types Yet',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add your first timber type to get started',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: timberTypes.length,
            itemBuilder: (context, index) {
              final timberType = timberTypes[index];
              final categoryColor =
                  _getCategoryColor(timberType.pricingCategoryId);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: categoryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.forest,
                      color: categoryColor,
                    ),
                  ),
                  title: Text(
                    timberType.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      if (timberType.description.isNotEmpty)
                        Text(
                          timberType.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: categoryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: categoryColor.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              _getCategoryName(timberType.pricingCategoryId),
                              style: TextStyle(
                                fontSize: 10,
                                color: categoryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '\$${timberType.defaultPricePerCubicFoot.toStringAsFixed(2)}/ft³',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.rule, size: 20),
                        tooltip: 'Price Rules',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PriceRulesScreen(
                                timberType: timberType,
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        tooltip: 'Edit',
                        onPressed: _isLoadingCategories
                            ? null
                            : () {
                                if (_categories.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Unable to load pricing categories. Please try again.'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                  return;
                                }
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => TimberTypeFormScreen(
                                      timberType: timberType,
                                      categories: _categories,
                                    ),
                                  ),
                                );
                              },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 20),
                        tooltip: 'Delete',
                        color: Colors.red,
                        onPressed: () => _deleteTimberType(timberType),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoadingCategories
            ? null
            : () {
                print('=== FAB clicked ===');
                print('Is loading: $_isLoadingCategories');
                print('Categories count: ${_categories.length}');
                print('Categories: ${_categories.map((c) => c.name).toList()}');

                if (_categories.isEmpty) {
                  print('ERROR: Categories are empty!');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Unable to load pricing categories. Please try again.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                print('Navigating to TimberTypeFormScreen with ${_categories.length} categories');
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => TimberTypeFormScreen(
                      categories: _categories,
                    ),
                  ),
                );
              },
        icon: const Icon(Icons.add),
        label: const Text('Add Timber Type'),
      ),
    );
  }
}
