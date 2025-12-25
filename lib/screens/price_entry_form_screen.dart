import 'package:flutter/material.dart';
import '../models/load.dart';
import '../models/price_entry.dart';
import '../models/tree.dart';
import '../services/price_entry_service.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';

class PriceEntryFormScreen extends StatefulWidget {
  final Load load;
  final PriceEntry? priceEntry; // null = create mode, non-null = edit mode

  const PriceEntryFormScreen({
    super.key,
    required this.load,
    this.priceEntry,
  });

  @override
  State<PriceEntryFormScreen> createState() => _PriceEntryFormScreenState();
}

class _PriceEntryFormScreenState extends State<PriceEntryFormScreen> {
  // Form key
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _priceController = TextEditingController();

  // Services
  final _priceEntryService = PriceEntryService();

  // State variables
  String? _selectedTimberType;
  final Set<String> _selectedTreeIds = {};
  List<String> _availableTimberTypes = [];
  List<Tree> _availableTrees = [];
  bool _isLoading = false;
  bool _isLoadingTrees = false;

  // Calculated values
  int _totalCubicFeet = 0;
  int _totalInches = 0;
  double _totalAmount = 0.0;

  // Sort state variables
  String? _sortField; // "length", "circumference", "volume", or null
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadAvailableTimberTypes();

    // Edit mode - pre-populate fields
    if (widget.priceEntry != null) {
      _priceController.text = widget.priceEntry!.pricePerUnit.toString();
      _selectedTimberType = widget.priceEntry!.timberTypeName;
      _selectedTreeIds.addAll(widget.priceEntry!.assignedTreeIds);
    }

    // Add listener for real-time calculation
    _priceController.addListener(_calculateTotals);
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  AppBar _buildAppBar() {
    final isEditMode = widget.priceEntry != null;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black87),
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isEditMode ? 'Edit Price Entry' : 'Create Price Entry',
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            widget.load.title,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Timber Type Dropdown
            _buildTimberTypeDropdown(),
            const SizedBox(height: 16),

            // 2. Price Input
            _buildPriceInput(),
            const SizedBox(height: 24),

            // 3. Tree Selection Section
            _buildTreeSelectionSection(),
            const SizedBox(height: 24),

            // 4. Preview Card
            _buildPreviewCard(),
            const SizedBox(height: 24),

            // 5. Save Button
            _buildSaveButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildTimberTypeDropdown() {
    final isEditMode = widget.priceEntry != null;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: DropdownButtonFormField<String>(
          value: _selectedTimberType,
          decoration: const InputDecoration(
            labelText: 'Timber Type',
            border: InputBorder.none,
            prefixIcon: Icon(Icons.forest),
          ),
          items: _availableTimberTypes.map((type) {
            return DropdownMenuItem(
              value: type,
              child: Text(type),
            );
          }).toList(),
          onChanged: isEditMode
              ? null
              : (value) {
                  setState(() {
                    _selectedTimberType = value;
                    _selectedTreeIds.clear(); // Clear selections when type changes
                    _availableTrees.clear();
                    _sortField = null; // Reset sort when type changes
                    _sortAscending = true;
                  });
                  if (value != null) {
                    _loadAvailableTrees(value);
                  }
                },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please select a timber type';
            }
            return null;
          },
        ),
      ),
    );
  }

  Widget _buildPriceInput() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: TextFormField(
        controller: _priceController,
        decoration: const InputDecoration(
          labelText: 'Price per Cubic Foot',
          prefixIcon: Icon(Icons.attach_money),
          prefixText: '\$ ',
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(16),
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: Validators.validatePrice,
      ),
    );
  }

  Widget _buildTreeSelectionSection() {
    if (_selectedTimberType == null) {
      return Card(
        elevation: 0,
        color: Colors.blue.shade50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.blue.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue.shade700),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Select a timber type to see available trees',
                  style: TextStyle(color: Colors.blue.shade700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingTrees) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_availableTrees.isEmpty) {
      return Card(
        elevation: 0,
        color: Colors.orange.shade50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.orange.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.orange.shade700),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No unpriced trees available for this timber type',
                  style: TextStyle(color: Colors.orange.shade700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Text(
            'Select Trees (${_selectedTreeIds.length}/${_availableTrees.length})',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        // Select All / Deselect All
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedTreeIds.addAll(_availableTrees.map((t) => t.id));
                    _calculateTotals();
                  });
                },
                icon: const Icon(Icons.check_circle, size: 18),
                label: const Text('Select All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF6B35),
                  side: const BorderSide(color: Color(0xFFFF6B35)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedTreeIds.clear();
                    _calculateTotals();
                  });
                },
                icon: const Icon(Icons.cancel, size: 18),
                label: const Text('Clear All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  side: BorderSide(color: Colors.grey.shade400),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Sort section
        _buildSortSection(),

        const SizedBox(height: 12),

        // Tree cards
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _sortTrees(_availableTrees).length,
          itemBuilder: (context, index) {
            final sortedTrees = _sortTrees(_availableTrees);
            final tree = sortedTrees[index];
            final isSelected = _selectedTreeIds.contains(tree.id);

            return _buildTreeCard(tree, index, isSelected);
          },
        ),
      ],
    );
  }

  Widget _buildTreeCard(Tree tree, int index, bool isSelected) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left orange accent bar
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: Color(0xFFFF6B35),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
            ),

            // Main content area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Badge + Tree type + Checkbox
                    Row(
                      children: [
                        // Orange circular badge with tree number
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF6B35),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Tree type name
                        Expanded(
                          child: Text(
                            tree.timberTypeName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        // Checkbox (replacing delete button position)
                        Checkbox(
                          value: isSelected,
                          onChanged: (bool? value) {
                            setState(() {
                              if (value == true) {
                                _selectedTreeIds.add(tree.id);
                              } else {
                                _selectedTreeIds.remove(tree.id);
                              }
                              _calculateTotals();
                            });
                          },
                          activeColor: const Color(0xFFFF6B35),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Row 2: 3-column measurement layout
                    Row(
                      children: [
                        // LENGTH column
                        Expanded(
                          child: _buildMeasurementColumn(
                            icon: Icons.straighten,
                            label: 'LENGTH',
                            value: '${tree.length} ft',
                          ),
                        ),

                        // CIRCUMFERENCE column
                        Expanded(
                          child: _buildMeasurementColumn(
                            icon: Icons.circle_outlined,
                            label: 'CIRCUM.',
                            value: '${tree.circumference} in',
                          ),
                        ),

                        // VOLUME column
                        Expanded(
                          child: _buildMeasurementColumn(
                            icon: Icons.view_in_ar_outlined,
                            label: 'VOLUME',
                            value: tree.volumeString,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementColumn({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Icon + Label row
        Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: const Color(0xFFFF6B35),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),

        // Value
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard() {
    if (_selectedTreeIds.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: AppTheme.gradientCardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Preview',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildPreviewRow('Selected trees', '${_selectedTreeIds.length}'),
            const SizedBox(height: 8),
            _buildPreviewRow(
                'Total volume', '$_totalCubicFeet ft³ $_totalInches in'),
            const SizedBox(height: 8),
            _buildPreviewRow(
              'Total amount',
              '\$${_totalAmount.toStringAsFixed(2)}',
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 13,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: highlight ? 18 : 14,
            fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    final isEditMode = widget.priceEntry != null;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed:
            (_selectedTreeIds.isNotEmpty && !_isLoading) ? _handleSave : null,
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                ),
              )
            : Icon(isEditMode ? Icons.save : Icons.add_circle, size: 20),
        label: Text(
          isEditMode ? 'Update Price Entry' : 'Create Price Entry',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.deepOrange,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  // Load timber types that have unpriced trees
  Future<void> _loadAvailableTimberTypes() async {
    final types =
        await _priceEntryService.getAvailableTimberTypes(widget.load.id);

    setState(() {
      _availableTimberTypes = types;
    });

    // If editing, load trees for the current timber type
    if (widget.priceEntry != null) {
      await _loadAvailableTrees(widget.priceEntry!.timberTypeName);
    }
  }

  // Load unpriced trees for selected timber type
  Future<void> _loadAvailableTrees(String timberTypeName) async {
    setState(() => _isLoadingTrees = true);

    try {
      final trees = await _priceEntryService.getUnpricedTreesByType(
        loadId: widget.load.id,
        timberTypeName: timberTypeName,
      );

      setState(() {
        _availableTrees = trees;
        _isLoadingTrees = false;
      });

      // Pre-select trees if editing
      if (widget.priceEntry != null) {
        setState(() {
          _selectedTreeIds.addAll(widget.priceEntry!.assignedTreeIds
              .where((id) => trees.any((t) => t.id == id)));
        });
      }

      _calculateTotals();
    } catch (e) {
      setState(() => _isLoadingTrees = false);
      _showSnackBar('Error loading trees: $e', Colors.red);
    }
  }

  // Calculate totals in real-time
  void _calculateTotals() {
    int cubicFeet = 0;
    int inches = 0;

    for (var tree in _availableTrees) {
      if (_selectedTreeIds.contains(tree.id)) {
        cubicFeet += tree.cubicFeet;
        inches += tree.inches;
      }
    }

    // Convert excess inches to cubic feet
    if (inches >= 12) {
      cubicFeet += inches ~/ 12;
      inches = inches % 12;
    }

    // Calculate amount
    final decimalCubicFeet = cubicFeet + (inches / 12);
    final price = double.tryParse(_priceController.text) ?? 0.0;
    final amount = decimalCubicFeet * price;

    setState(() {
      _totalCubicFeet = cubicFeet;
      _totalInches = inches;
      _totalAmount = amount;
    });
  }

  // Sort trees based on current sort settings
  List<Tree> _sortTrees(List<Tree> trees) {
    if (_sortField == null) {
      return trees; // No sorting, return as-is
    }

    // Create a mutable copy to sort
    final sortedTrees = List<Tree>.from(trees);

    sortedTrees.sort((a, b) {
      int comparison;

      switch (_sortField) {
        case 'length':
          comparison = a.length.compareTo(b.length);
          break;
        case 'circumference':
          comparison = a.circumference.compareTo(b.circumference);
          break;
        case 'volume':
          // Calculate total volume in inches for accurate comparison
          final aVolume = (a.cubicFeet * 12) + a.inches;
          final bVolume = (b.cubicFeet * 12) + b.inches;
          comparison = aVolume.compareTo(bVolume);
          break;
        default:
          return 0;
      }

      // Reverse comparison if descending
      return _sortAscending ? comparison : -comparison;
    });

    return sortedTrees;
  }

  // Save handler
  Future<void> _handleSave() async {
    // 1. Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // 2. Validate tree selection
    if (_selectedTreeIds.isEmpty) {
      _showSnackBar('Please select at least one tree', Colors.red);
      return;
    }

    // 3. Set loading state
    setState(() => _isLoading = true);

    // 4. Call service
    final result = widget.priceEntry == null
        ? await _priceEntryService.createPriceEntry(
            loadId: widget.load.id,
            timberTypeName: _selectedTimberType!,
            pricePerUnit: double.parse(_priceController.text),
            treeIds: _selectedTreeIds.toList(),
          )
        : await _priceEntryService.updatePriceEntry(
            loadId: widget.load.id,
            priceEntryId: widget.priceEntry!.id,
            pricePerUnit: double.parse(_priceController.text),
            treeIds: _selectedTreeIds.toList(),
          );

    // 5. Clear loading state
    setState(() => _isLoading = false);

    // 6. Handle result
    if (!mounted) return;

    if (result['success'] == true) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']),
          backgroundColor: AppTheme.successColor,
        ),
      );
    } else {
      _showSnackBar(result['message'], Colors.red);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
      ),
    );
  }

  // Sort UI Widget
  Widget _buildSortSection() {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // "Sort By" label
            const Text(
              'Sort By',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),

            // Sort buttons row
            Row(
              children: [
                _buildSortButton('Length', 'length'),
                const SizedBox(width: 8),
                _buildSortButton('Circum.', 'circumference'),
                const SizedBox(width: 8),
                _buildSortButton('Volume', 'volume'),
              ],
            ),

            // Status and Clear Sort row
            if (_sortField != null) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Status text
                  Text(
                    _getSortStatusText(),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  // Clear Sort button
                  GestureDetector(
                    onTap: _clearSort,
                    child: const Text(
                      'Clear Sort',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFFFF6B35),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSortButton(String label, String field) {
    final isActive = _sortField == field;

    return Expanded(
      child: ElevatedButton(
        onPressed: () => _toggleSort(field),
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isActive ? const Color(0xFFFF6B35) : Colors.grey.shade200,
          foregroundColor: isActive ? Colors.white : Colors.black87,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: 4),
              Icon(
                _sortAscending ? Icons.arrow_downward : Icons.arrow_upward,
                size: 14,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _toggleSort(String field) {
    setState(() {
      if (_sortField == field) {
        // Same field clicked - toggle direction
        _sortAscending = !_sortAscending;
      } else {
        // Different field clicked - set new field and reset to ascending
        _sortField = field;
        _sortAscending = true;
      }
    });
  }

  void _clearSort() {
    setState(() {
      _sortField = null;
      _sortAscending = true;
    });
  }

  String _getSortStatusText() {
    if (_sortField == null) return '';

    final fieldName =
        _sortField == 'circumference' ? 'circumference' : _sortField!;
    final direction = _sortAscending ? 'Low to High' : 'High to Low';

    return 'Sorted by $fieldName ($direction)';
  }
}
