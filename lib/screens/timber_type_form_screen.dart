import 'package:flutter/material.dart';
import '../models/timber_type_model.dart';
import '../models/pricing_category_model.dart';
import '../services/timber_type_service.dart';

class TimberTypeFormScreen extends StatefulWidget {
  final TimberTypeModel? timberType; // null for add, value for edit
  final List<PricingCategoryModel> categories;

  const TimberTypeFormScreen({
    super.key,
    this.timberType,
    required this.categories,
  });

  @override
  State<TimberTypeFormScreen> createState() => _TimberTypeFormScreenState();
}

class _TimberTypeFormScreenState extends State<TimberTypeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _defaultPriceController = TextEditingController();
  final TimberTypeService _timberTypeService = TimberTypeService();

  String? _selectedCategoryId;
  bool _isLoading = false;
  bool get _isEditMode => widget.timberType != null;

  @override
  void initState() {
    super.initState();

    // Validate categories are available
    if (widget.categories.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: No pricing categories available'),
            backgroundColor: Colors.red,
          ),
        );
        Navigator.pop(context);
      });
      return;
    }

    if (_isEditMode) {
      _nameController.text = widget.timberType!.name;
      _descriptionController.text = widget.timberType!.description;
      _defaultPriceController.text =
          widget.timberType!.defaultPricePerCubicFoot.toStringAsFixed(2);
      _selectedCategoryId = widget.timberType!.pricingCategoryId;
    } else {
      // Default to first category
      _selectedCategoryId = widget.categories.isNotEmpty
          ? widget.categories.first.categoryId
          : null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _defaultPriceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedCategoryId == null) {
      _showError('Please select a pricing category');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final timberType = TimberTypeModel(
        timberTypeId: _isEditMode ? widget.timberType!.timberTypeId : '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        pricingCategoryId: _selectedCategoryId!,
        defaultPricePerCubicFoot: double.parse(_defaultPriceController.text),
        isActive: true,
        createdAt: _isEditMode ? widget.timberType!.createdAt : now,
        updatedAt: now,
      );

      if (_isEditMode) {
        await _timberTypeService.updateTimberType(timberType);
        if (mounted) {
          _showSuccess('Timber type updated successfully');
        }
      } else {
        await _timberTypeService.createTimberType(timberType);
        if (mounted) {
          _showSuccess('Timber type created successfully');
        }
      }

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        _showError('Error saving timber type: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Debug logging
    print('=== TimberTypeFormScreen build ===');
    print('Categories count: ${widget.categories.length}');
    print('Categories: ${widget.categories.map((c) => c.name).toList()}');
    print('Selected category ID: $_selectedCategoryId');

    // Guard against empty categories - prevent layout errors
    if (widget.categories.isEmpty) {
      print('WARNING: Categories are empty!');
      return Scaffold(
        appBar: AppBar(
          title: Text(_isEditMode ? 'Edit Timber Type' : 'Add Timber Type'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Timber Type' : 'Add Timber Type'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Name Field
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Timber Type Name *',
                  hintText: 'e.g., Teak, Mahogany, Oak',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.forest),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Description Field
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'Description (Optional)',
                  hintText: 'Add notes about this timber type',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.description),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 20),

              // Pricing Category Dropdown
              DropdownButtonFormField<String>(
                value: _selectedCategoryId,
                decoration: InputDecoration(
                  labelText: 'Pricing Category *',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.category),
                ),
                items: widget.categories.map((category) {
                  Color color = Colors.blue;
                  if (category.categoryId.contains('b')) color = Colors.green;
                  if (category.categoryId.contains('c')) color = Colors.orange;

                  return DropdownMenuItem(
                    value: category.categoryId,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(category.name),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedCategoryId = value);
                },
                validator: (value) {
                  if (value == null) {
                    return 'Please select a pricing category';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Category Info Card
              if (_selectedCategoryId != null)
                _buildCategoryInfoCard(_selectedCategoryId!),
              const SizedBox(height: 20),

              // Default Price Field
              TextFormField(
                controller: _defaultPriceController,
                decoration: InputDecoration(
                  labelText: 'Default Price per Cubic Foot *',
                  hintText: '0.00',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.attach_money),
                  suffixText: '/ ft³',
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Price is required';
                  }
                  final price = double.tryParse(value);
                  if (price == null || price <= 0) {
                    return 'Please enter a valid price';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Info Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'You can add measurement-based price rules after saving',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Save Button
              ElevatedButton(
                onPressed: _isLoading ? null : _save,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEditMode ? 'Update' : 'Create'),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildCategoryInfoCard(String categoryId) {
    // Safety check
    if (widget.categories.isEmpty) {
      return const SizedBox.shrink();
    }

    final category = widget.categories.firstWhere(
      (c) => c.categoryId == categoryId,
      orElse: () => widget.categories.first,
    );

    Color color = Colors.blue;
    if (categoryId.contains('b')) color = Colors.green;
    if (categoryId.contains('c')) color = Colors.orange;

    String description = '';
    switch (category.evaluationLogic) {
      case EvaluationLogic.circumferenceOnly:
        description =
            'Price depends only on circumference. Length does not affect price.';
        break;
      case EvaluationLogic.lengthOnly:
        description =
            'Price depends only on length. Circumference does not affect price.';
        break;
      case EvaluationLogic.combined:
        description = 'Price depends on both length AND circumference.';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        description,
        style: TextStyle(fontSize: 12, color: color),
      ),
    );
  }
}
