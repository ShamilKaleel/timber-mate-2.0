import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/load.dart';
import '../models/tree.dart';
import '../models/timber_type.dart';
import '../services/load_service.dart';
import '../services/tree_service.dart';
import '../services/timber_type_service.dart';
import '../services/auth_service.dart';
import '../services/hoppus_service.dart';

class LoadFormScreen extends StatefulWidget {
  final Load? load; // Null for create, non-null for edit

  const LoadFormScreen({super.key, this.load});

  @override
  State<LoadFormScreen> createState() => _LoadFormScreenState();
}

class _LoadFormScreenState extends State<LoadFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _lengthController = TextEditingController();
  final _circumferenceController = TextEditingController();
  final _noteController = TextEditingController();

  final _loadService = LoadService();
  final _treeService = TreeService();
  final _timberTypeService = TimberTypeService();
  final _authService = AuthService();

  String? _selectedTimberType;
  String? _currentLoadId; // Stores the load ID being worked on
  List<TimberType> _availableTimberTypes = [];
  bool _isLoading = false;
  bool _isCreatingLoad = false;
  String? _calculatedVolume;
  int _treeCount = 0;

  @override
  void initState() {
    super.initState();

    if (widget.load != null) {
      // Edit mode - load existing data
      _currentLoadId = widget.load!.id;
      _titleController.text = widget.load!.title;
      _noteController.text = widget.load!.note ?? '';
    } else {
      // Create mode - create draft load immediately
      _createDraftLoad();
    }

    _loadTimberTypes();
    _lengthController.addListener(_calculateVolume);
    _circumferenceController.addListener(_calculateVolume);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _lengthController.dispose();
    _circumferenceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _createDraftLoad() async {
    setState(() {
      _isCreatingLoad = true;
    });

    final userId = _authService.currentUser?.uid;
    if (userId == null) {
      _showSnackBar('User not authenticated', Colors.red);
      setState(() {
        _isCreatingLoad = false;
      });
      return;
    }

    // Create draft load with default title
    final result = await _loadService.createLoad(
      userId: userId,
      title: 'Untitled Load',
      note: null,
    );

    if (result['success'] == true) {
      setState(() {
        _currentLoadId = result['id'];
        _titleController.text = 'Untitled Load';
        _isCreatingLoad = false;
      });
    } else {
      _showSnackBar('Failed to create draft: ${result['message']}', Colors.red);
      setState(() {
        _isCreatingLoad = false;
      });
    }
  }

  void _loadTimberTypes() async {
    final userId = _authService.currentUser?.uid;
    if (userId == null) return;

    _timberTypeService.getTimberTypes(userId).listen((types) {
      setState(() {
        // Only show active timber types
        _availableTimberTypes = types.where((t) => t.isActive).toList();
      });
    });
  }

  void _calculateVolume() {
    if (_lengthController.text.isEmpty ||
        _circumferenceController.text.isEmpty) {
      setState(() {
        _calculatedVolume = null;
      });
      return;
    }

    final length = int.tryParse(_lengthController.text);
    final circumference = int.tryParse(_circumferenceController.text);

    if (length == null ||
        circumference == null ||
        length <= 0 ||
        circumference <= 0) {
      setState(() {
        _calculatedVolume = null;
      });
      return;
    }

    final calculation = HoppusService.calculate(
      length.toDouble(),
      circumference.toDouble(),
    );

    if (calculation.isValid) {
      setState(() {
        _calculatedVolume =
            '${calculation.cubicFeet} ft³ ${calculation.inches} in';
      });
    } else {
      setState(() {
        _calculatedVolume = null;
      });
    }
  }

  Future<void> _addTree() async {
    if (_currentLoadId == null) {
      _showSnackBar('Load not ready, please wait', Colors.orange);
      return;
    }

    if (_selectedTimberType == null) {
      _showSnackBar('Please select a timber type', Colors.red);
      return;
    }

    final length = int.tryParse(_lengthController.text);
    final circumference = int.tryParse(_circumferenceController.text);

    if (length == null ||
        circumference == null ||
        length <= 0 ||
        circumference <= 0) {
      _showSnackBar('Please enter valid measurements', Colors.red);
      return;
    }

    // Always add to Firestore immediately
    final result = await _treeService.addTree(
      loadId: _currentLoadId!,
      timberTypeName: _selectedTimberType!,
      length: length,
      circumference: circumference,
    );

    if (result['success'] == true) {
      // Update load totals
      await _loadService.updateLoadTotals(_currentLoadId!);
      _clearTreeInputs();
      _showSnackBar('Tree added', Colors.green);
    } else {
      _showSnackBar(result['message'], Colors.red);
    }
  }

  void _clearTreeInputs() {
    setState(() {
      // Keep timber type selected for easier consecutive entries
      _lengthController.clear();
      _circumferenceController.clear();
      _calculatedVolume = null;
    });
  }

  Future<void> _deleteTree(Tree tree) async {
    if (_currentLoadId == null) return;

    final result = await _treeService.deleteTree(
      loadId: _currentLoadId!,
      treeId: tree.id,
    );

    if (result['success'] == true) {
      // Update load totals
      await _loadService.updateLoadTotals(_currentLoadId!);
      _showSnackBar('Tree deleted', Colors.green);
    } else {
      _showSnackBar(result['message'], Colors.red);
    }
  }

  Future<void> _saveLoad() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_currentLoadId == null) {
      _showSnackBar('Load not ready', Colors.red);
      return;
    }

    // Defensive check: Ensure at least one tree has been added
    if (_treeCount == 0) {
      _showSnackBar('Please add at least one tree before completing the load',
          Colors.red);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    // Update title, note, and status to 'completed'
    final updateResult = await _loadService.updateLoad(
      id: _currentLoadId!,
      title: _titleController.text,
      note: _noteController.text.isEmpty ? null : _noteController.text,
      status: 'completed',
    );

    setState(() {
      _isLoading = false;
    });

    if (updateResult['success'] == true) {
      if (mounted) {
        Navigator.pop(context);
        _showSnackBar(
          widget.load?.status == 'draft' ? 'Load completed' : 'Load updated',
          Colors.green,
        );
      }
    } else {
      _showSnackBar(updateResult['message'], Colors.red);
    }
  }

  Future<void> _updateLoadMetadata() async {
    // Update title and note without changing status
    if (_currentLoadId == null) return;

    await _loadService.updateLoad(
      id: _currentLoadId!,
      title: _titleController.text.isEmpty
          ? 'Untitled Load'
          : _titleController.text,
      note: _noteController.text.isEmpty ? null : _noteController.text,
    );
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

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.load != null;
    final isDraft = widget.load?.status == 'draft' || !isEditMode;

    // Show loading screen while creating draft load
    if (_isCreatingLoad) {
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
                'Create Load',
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Setting up...',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Creating draft load...'),
            ],
          ),
        ),
      );
    }

    // Main form
    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) async {
        if (didPop && !isEditMode) {
          // Save title/note metadata before leaving (for new loads)
          await _updateLoadMetadata();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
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
              Text(
                isEditMode ? 'Edit Load' : 'Create Load',
                style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  Text(
                    DateFormat('MMM d, yyyy').format(widget.load?.date ?? DateTime.now()),
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDraft ? Colors.orange.shade100 : Colors.green.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isDraft ? 'Draft' : 'Completed',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isDraft ? Colors.orange.shade700 : Colors.green.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Title Field
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: TextFormField(
                            controller: _titleController,
                            decoration: const InputDecoration(
                              labelText: 'Title',
                              hintText: 'Enter load title',
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter a title';
                              }
                              return null;
                            },
                            onChanged: (value) {
                              // Auto-save title after typing
                              Future.delayed(const Duration(seconds: 1), () {
                                _updateLoadMetadata();
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Quick Add Tree Section (Orange Gradient Card)
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFFF6B00),
                              Color(0xFFFF8E3C),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.orange.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header
                              const Row(
                                children: [
                                  Icon(Icons.add,
                                      color: Colors.white, size: 20),
                                  SizedBox(width: 4),
                                  Text(
                                    'Quick Add Tree',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Input Row
                              Row(
                                children: [
                                  // Timber Type Dropdown
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: DropdownButtonFormField<String>(
                                        value: _selectedTimberType,
                                        isDense: true,
                                        menuMaxHeight: 200,
                                        decoration: const InputDecoration(
                                          hintText: 'Type',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                          border: InputBorder.none,
                                        ),
                                        items:
                                            _availableTimberTypes.map((type) {
                                          return DropdownMenuItem(
                                            value: type.name,
                                            child: Text(type.name,
                                                style: const TextStyle(
                                                    fontSize: 14)),
                                          );
                                        }).toList(),
                                        onChanged: (value) {
                                          setState(() {
                                            _selectedTimberType = value;
                                          });
                                        },
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Length Field
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: TextFormField(
                                        controller: _lengthController,
                                        decoration: const InputDecoration(
                                          hintText: 'Length (ft)',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                          border: InputBorder.none,
                                        ),
                                        style: const TextStyle(fontSize: 14),
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Circumference Field
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: TextFormField(
                                        controller: _circumferenceController,
                                        decoration: const InputDecoration(
                                          hintText: 'Circum. (in)',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                          border: InputBorder.none,
                                        ),
                                        style: const TextStyle(fontSize: 14),
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Volume and Add Button Row
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Volume Display
                                  Text(
                                    _calculatedVolume != null
                                        ? 'Volume: $_calculatedVolume'
                                        : 'Enter values to calculate',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                  // Add Button
                                  ElevatedButton.icon(
                                    onPressed: _addTree,
                                    icon: const Icon(Icons.check, size: 16),
                                    label: const Text('Add'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.deepOrange,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      elevation: 0,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Total Volume Summary (Grouped by Timber Type)
                      if (_currentLoadId != null)
                        StreamBuilder<List<Tree>>(
                          stream: _treeService.getTrees(_currentLoadId!),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData || snapshot.data!.isEmpty) {
                              return const SizedBox.shrink();
                            }

                            final trees = snapshot.data!;

                            // Group trees by timber type and calculate totals
                            final Map<String, Map<String, dynamic>>
                                groupedTotals = {};

                            for (var tree in trees) {
                              if (!groupedTotals
                                  .containsKey(tree.timberTypeName)) {
                                groupedTotals[tree.timberTypeName] = {
                                  'count': 0,
                                  'totalCubicFeet': 0,
                                  'totalInches': 0,
                                };
                              }

                              groupedTotals[tree.timberTypeName]!['count'] += 1;
                              groupedTotals[tree.timberTypeName]![
                                  'totalCubicFeet'] += tree.cubicFeet;
                              groupedTotals[tree.timberTypeName]![
                                  'totalInches'] += tree.inches;
                            }

                            // Convert excess inches to cubic feet
                            groupedTotals.forEach((key, value) {
                              final totalInches = value['totalInches'] as int;
                              final extraCubicFeet = totalInches ~/ 12;
                              final remainingInches = totalInches % 12;

                              value['totalCubicFeet'] =
                                  (value['totalCubicFeet'] as int) +
                                      extraCubicFeet;
                              value['totalInches'] = remainingInches;
                            });

                            return Card(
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
                                      'Total Volume',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    ...groupedTotals.entries.map((entry) {
                                      final typeName = entry.key;
                                      final count = entry.value['count'] as int;
                                      final cubicFeet =
                                          entry.value['totalCubicFeet'] as int;
                                      final inches =
                                          entry.value['totalInches'] as int;

                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '$typeName:',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '$cubicFeet ft³ $inches in',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.deepOrange,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '($count trees)',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 16),

                      // Added Trees List (StreamBuilder)
                      if (_currentLoadId != null)
                        StreamBuilder<List<Tree>>(
                          stream: _treeService.getTrees(_currentLoadId!),
                          builder: (context, snapshot) {
                            // Update tree count state
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              final newCount = snapshot.data?.length ?? 0;
                              if (_treeCount != newCount) {
                                setState(() => _treeCount = newCount);
                              }
                            });

                            if (!snapshot.hasData || snapshot.data!.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    return CustomPaint(
                                      painter: DashedBorderPainter(
                                        color: Colors.grey.shade400,
                                        strokeWidth: 1.5,
                                        dashWidth: 6,
                                        dashSpace: 4,
                                        radius: 12,
                                      ),
                                      child: Container(
                                        width: constraints.maxWidth,
                                        padding: const EdgeInsets.all(32),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 56,
                                              height: 56,
                                              decoration: BoxDecoration(
                                                color: Colors.orange.shade50,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.add,
                                                size: 28,
                                                color: Colors.deepOrange,
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            const Text(
                                              'No trees added yet',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.black87,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Use the form above to add trees',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.grey.shade500,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            }

                            final trees = snapshot.data!;
                            final totalTrees = trees.length;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Trees List ($totalTrees)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 12),
                                ...trees.asMap().entries.map((entry) {
                                  final position =
                                      entry.key; // 0-based position
                                  final index = position +
                                      1; // Position 0 = Tree #1, Position 1 = Tree #2, etc.
                                  final tree = entry.value;

                                  return Card(
                                    elevation: 0,
                                    color: Colors.white,
                                    margin: const EdgeInsets.only(bottom: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      side: BorderSide(
                                          color: Colors.grey.shade300),
                                    ),
                                    child: IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          // Vertical orange bar on left
                                          Container(
                                            width: 4,
                                            decoration: const BoxDecoration(
                                              color: Colors.deepOrange,
                                              borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(8),
                                                bottomLeft: Radius.circular(8),
                                              ),
                                            ),
                                          ),

                                          // Main content
                                          Expanded(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.all(12.0),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  // Row 1: Badge, Type name, Delete icon
                                                  Row(
                                                    children: [
                                                      // Orange circular badge with number
                                                      Container(
                                                        width: 32,
                                                        height: 32,
                                                        decoration:
                                                            const BoxDecoration(
                                                          color:
                                                              Colors.deepOrange,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                        child: Center(
                                                          child: Text(
                                                            '$index',
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),

                                                      // Timber type name
                                                      Expanded(
                                                        child: Text(
                                                          tree.timberTypeName,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 16,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color:
                                                                Colors.black87,
                                                          ),
                                                        ),
                                                      ),

                                                      // Delete icon
                                                      IconButton(
                                                        icon: Icon(
                                                            Icons
                                                                .delete_outline,
                                                            color: Colors
                                                                .grey.shade600,
                                                            size: 22),
                                                        onPressed: () =>
                                                            _deleteTree(tree),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        constraints:
                                                            const BoxConstraints(
                                                          minWidth: 36,
                                                          minHeight: 36,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),

                                                  // Row 2: Three columns with icons
                                                  Row(
                                                    children: [
                                                      // LENGTH column
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                const Icon(
                                                                    Icons
                                                                        .straighten,
                                                                    size: 14,
                                                                    color: Colors
                                                                        .deepOrange),
                                                                const SizedBox(
                                                                    width: 4),
                                                                Text(
                                                                  'LENGTH',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Colors
                                                                        .grey
                                                                        .shade500,
                                                                    letterSpacing:
                                                                        0.5,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            Text(
                                                              '${tree.length} ft',
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color: Colors
                                                                    .black87,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),

                                                      // CIRCUM. column
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                const Icon(
                                                                    Icons
                                                                        .circle_outlined,
                                                                    size: 14,
                                                                    color: Colors
                                                                        .deepOrange),
                                                                const SizedBox(
                                                                    width: 4),
                                                                Text(
                                                                  'CIRCUM.',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Colors
                                                                        .grey
                                                                        .shade500,
                                                                    letterSpacing:
                                                                        0.5,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            Text(
                                                              '${tree.circumference} in',
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color: Colors
                                                                    .black87,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),

                                                      // VOLUME column
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                const Icon(
                                                                    Icons
                                                                        .view_in_ar_outlined,
                                                                    size: 14,
                                                                    color: Colors
                                                                        .deepOrange),
                                                                const SizedBox(
                                                                    width: 4),
                                                                Text(
                                                                  'VOLUME',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Colors
                                                                        .grey
                                                                        .shade500,
                                                                    letterSpacing:
                                                                        0.5,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            Text(
                                                              tree.volumeString,
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color: Colors
                                                                    .black87,
                                                              ),
                                                            ),
                                                          ],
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
                                }).toList(),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 16),

                      // Note Field
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: TextFormField(
                            controller: _noteController,
                            decoration: const InputDecoration(
                              labelText: 'Note (Optional)',
                              hintText: 'Add any notes',
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            maxLines: 3,
                            onChanged: (value) {
                              // Auto-save note after typing
                              Future.delayed(const Duration(seconds: 1), () {
                                _updateLoadMetadata();
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Complete/Update Load Button at Bottom
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // Helper text when no trees added
                      if (_treeCount == 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.blue.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Add at least one tree to complete this load',
                                    style: TextStyle(
                                      color: Colors.blue.shade700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Complete/Update Button
                      FilledButton.icon(
                        onPressed:
                            (_treeCount > 0 && !_isLoading) ? _saveLoad : null,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor:
                                      AlwaysStoppedAnimation(Colors.white),
                                ),
                              )
                            : Icon(
                                isDraft ? Icons.check_circle : Icons.save,
                                size: 20,
                              ),
                        label: Text(
                          isDraft ? 'Complete Load' : 'Update Load',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.deepOrange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Custom painter for dashed border
class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1,
    this.dashWidth = 5,
    this.dashSpace = 3,
    this.radius = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path();
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );
    path.addRRect(rrect);

    final dashPath = Path();
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        dashPath.addPath(
          metric.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }

    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) =>
      color != oldDelegate.color ||
      strokeWidth != oldDelegate.strokeWidth ||
      dashWidth != oldDelegate.dashWidth ||
      dashSpace != oldDelegate.dashSpace ||
      radius != oldDelegate.radius;
}
