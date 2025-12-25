import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/load.dart';
import '../models/tree.dart';
import '../services/tree_service.dart';
import '../widgets/load_menu_button.dart';
import 'load_form_screen.dart';

class LoadViewScreen extends StatefulWidget {
  final Load load;

  const LoadViewScreen({super.key, required this.load});

  @override
  State<LoadViewScreen> createState() => _LoadViewScreenState();
}

class _LoadViewScreenState extends State<LoadViewScreen> {
  final _treeService = TreeService();

  // Filter state
  bool _showFilter = false;
  String? _lengthCondition; // "higher" or "lower"
  String? _circumferenceCondition; // "higher" or "lower"
  final _lengthController = TextEditingController();
  final _circumferenceController = TextEditingController();
  bool _isFilterActive = false;
  int? _lengthValue;
  int? _circumferenceValue;
  List<String> _selectedTimberTypes = [];
  List<String> _availableTimberTypes = [];

  // Sort state variables
  String? _sortField; // "length", "circumference", "volume", or null
  bool _sortAscending =
      true; // true = ascending (Low to High), false = descending (High to Low)

  @override
  void dispose() {
    _lengthController.dispose();
    _circumferenceController.dispose();
    super.dispose();
  }

  List<String> _getUniqueTimberTypes(List<Tree> trees) {
    final types = trees.map((tree) => tree.timberTypeName).toSet().toList();
    types.sort(); // Alphabetically sort for consistency
    return types;
  }

  void _applyFilter() {
    final lengthValue = int.tryParse(_lengthController.text);
    final circumferenceValue = int.tryParse(_circumferenceController.text);

    if ((_lengthCondition != null && lengthValue == null) ||
        (_circumferenceCondition != null && circumferenceValue == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid numeric values'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _lengthValue = lengthValue;
      _circumferenceValue = circumferenceValue;
      _isFilterActive = _lengthValue != null ||
          _circumferenceValue != null ||
          _selectedTimberTypes.isNotEmpty;
      _showFilter = false;
    });
  }

  void _clearFilter() {
    setState(() {
      _lengthCondition = null;
      _circumferenceCondition = null;
      _lengthController.clear();
      _circumferenceController.clear();
      _lengthValue = null;
      _circumferenceValue = null;
      _selectedTimberTypes.clear();
      _isFilterActive = false;
      _showFilter = false;
    });
  }

  List<Tree> _filterTrees(List<Tree> trees) {
    if (!_isFilterActive) return trees;

    return trees.where((tree) {
      bool matchesLength = true;
      bool matchesCircumference = true;

      // Length condition
      if (_lengthValue != null && _lengthCondition != null) {
        if (_lengthCondition == 'higher') {
          matchesLength = tree.length > _lengthValue!;
        } else {
          matchesLength = tree.length <= _lengthValue!;
        }
      }

      // Circumference condition
      if (_circumferenceValue != null && _circumferenceCondition != null) {
        if (_circumferenceCondition == 'higher') {
          matchesCircumference = tree.circumference > _circumferenceValue!;
        } else {
          matchesCircumference = tree.circumference <= _circumferenceValue!;
        }
      }

      // Timber type condition (OR logic for multiple types)
      bool matchesTimberType = _selectedTimberTypes.isEmpty ||
          _selectedTimberTypes.contains(tree.timberTypeName);

      // All conditions must be true (AND logic)
      return matchesLength && matchesCircumference && matchesTimberType;
    }).toList();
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

  Map<String, String> _calculateFilteredTotals(List<Tree> filteredTrees) {
    final Map<String, Map<String, int>> totalsMap = {};

    for (var tree in filteredTrees) {
      final typeName = tree.timberTypeName;

      if (!totalsMap.containsKey(typeName)) {
        totalsMap[typeName] = {'cubicFeet': 0, 'inches': 0};
      }

      totalsMap[typeName]!['cubicFeet'] =
          totalsMap[typeName]!['cubicFeet']! + tree.cubicFeet;
      totalsMap[typeName]!['inches'] =
          totalsMap[typeName]!['inches']! + tree.inches;

      // Handle inch overflow (12 inches = 1 cubic foot)
      if (totalsMap[typeName]!['inches']! >= 12) {
        final extraFeet = totalsMap[typeName]!['inches']! ~/ 12;
        totalsMap[typeName]!['cubicFeet'] =
            totalsMap[typeName]!['cubicFeet']! + extraFeet;
        totalsMap[typeName]!['inches'] = totalsMap[typeName]!['inches']! % 12;
      }
    }

    final Map<String, String> totals = {};
    totalsMap.forEach((typeName, values) {
      totals[typeName] =
          '${values['cubicFeet']} cubic feet ${values['inches']} inches';
    });

    return totals;
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMMM dd, yyyy');
    final isDraft = widget.load.status == 'draft';

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Load Details',
              style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Row(
              children: [
                Text(
                  DateFormat('MMM d, yyyy').format(widget.load.date),
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDraft
                        ? Colors.orange.shade100
                        : Colors.green.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isDraft ? 'Draft' : 'Completed',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDraft
                          ? Colors.orange.shade700
                          : Colors.green.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          LoadMenuButton(
            load: widget.load,
            onEdit: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => LoadFormScreen(load: widget.load),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title Card
            if (widget.load.title.isNotEmpty)
              Card(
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
                      Text(
                        'Title',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.load.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),

            // Note Card (if exists)
            if (widget.load.note != null && widget.load.note!.isNotEmpty)
              Card(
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
                      Text(
                        'Note',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.load.note!,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (widget.load.note != null && widget.load.note!.isNotEmpty)
              const SizedBox(height: 16),

            // Filter Section
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.filter_list,
                      color:
                          _isFilterActive ? Colors.blue : Colors.grey.shade700,
                    ),
                    title: Text(
                      _isFilterActive ? 'Filter Active' : 'Filter Trees',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _isFilterActive ? Colors.blue : null,
                      ),
                    ),
                    trailing: Icon(
                      _showFilter ? Icons.expand_less : Icons.expand_more,
                    ),
                    onTap: () {
                      setState(() {
                        _showFilter = !_showFilter;
                      });
                    },
                  ),
                  if (_showFilter)
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Length Filter
                          Text(
                            'Length (feet)',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  value: _lengthCondition,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  hint: const Text('Select'),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'higher',
                                      child: Text('Higher than'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'lower',
                                      child: Text('Lower than'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() {
                                      _lengthCondition = value;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: TextFormField(
                                  controller: _lengthController,
                                  decoration: InputDecoration(
                                    hintText: 'Value',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Circumference Filter
                          Text(
                            'Circumference (inches)',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  value: _circumferenceCondition,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  hint: const Text('Select'),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'higher',
                                      child: Text('Higher than'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'lower',
                                      child: Text('Lower than'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() {
                                      _circumferenceCondition = value;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: TextFormField(
                                  controller: _circumferenceController,
                                  decoration: InputDecoration(
                                    hintText: 'Value',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Timber Type Filter
                          Text(
                            'Timber Type',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          if (_availableTimberTypes.isEmpty)
                            const Text(
                              'No timber types available',
                              style: TextStyle(
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _availableTimberTypes.map((typeName) {
                                final isSelected =
                                    _selectedTimberTypes.contains(typeName);
                                return FilterChip(
                                  label: Text(typeName),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    setState(() {
                                      if (selected) {
                                        _selectedTimberTypes.add(typeName);
                                      } else {
                                        _selectedTimberTypes.remove(typeName);
                                      }
                                      // Update filter active state immediately
                                      _isFilterActive = _lengthValue != null ||
                                          _circumferenceValue != null ||
                                          _selectedTimberTypes.isNotEmpty;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          const SizedBox(height: 16),

                          // Buttons
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _clearFilter,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  child: const Text('Clear'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _applyFilter,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  child: const Text('Apply Filter'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Sort section
            _buildSortSection(),
            const SizedBox(height: 16),

            // Trees Section Header
            Text(
              'Trees',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),

            // Trees List (StreamBuilder)
            StreamBuilder<List<Tree>>(
              stream: _treeService.getTrees(widget.load.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Error loading trees: ${snapshot.error}',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.forest,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No trees in this load',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final allTrees = snapshot.data!;

                // Extract unique timber types from trees
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final uniqueTypes = _getUniqueTimberTypes(allTrees);
                  if (_availableTimberTypes.length != uniqueTypes.length ||
                      !_availableTimberTypes
                          .every((type) => uniqueTypes.contains(type))) {
                    setState(() {
                      _availableTimberTypes = uniqueTypes;
                    });
                  }
                });

                final filteredTrees = _sortTrees(_filterTrees(allTrees));
                final filteredTotals = _calculateFilteredTotals(filteredTrees);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tree count info
                    Text(
                      _isFilterActive
                          ? 'Showing ${filteredTrees.length} of ${allTrees.length} trees'
                          : '${allTrees.length} ${allTrees.length == 1 ? 'tree' : 'trees'}',
                      style: TextStyle(
                        color: _isFilterActive
                            ? Colors.blue
                            : Colors.grey.shade600,
                        fontSize: 14,
                        fontWeight: _isFilterActive
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Filtered/All Trees List
                    if (filteredTrees.isEmpty && _isFilterActive)
                      Card(
                        color: Colors.orange.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'No trees match the filter criteria',
                            style: TextStyle(color: Colors.orange.shade700),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      ...filteredTrees.map((tree) => Card(
                            margin: EdgeInsets.zero,
                            elevation: 0,
                            color: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green.shade100,
                                child: Icon(
                                  Icons.forest,
                                  color: Colors.green.shade700,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                tree.timberTypeName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    'Length: ${tree.length} ft  •  Circumference: ${tree.circumference} in',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Volume: ${tree.volumeString}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),

                    // Totals by Type (from filtered results)
                    if (filteredTotals.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Card(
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
                              Row(
                                children: [
                                  Icon(
                                    Icons.bar_chart,
                                    size: 20,
                                    color: Colors.blue.shade700,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _isFilterActive
                                        ? 'Total Volume (Filtered)'
                                        : 'Total Volume by Type',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue.shade900,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ...filteredTotals.entries.map((entry) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${entry.key} — ${entry.value}',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.blue.shade900,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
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
                _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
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
