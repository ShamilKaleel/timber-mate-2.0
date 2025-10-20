import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  List<Tree> _trees = [];
  List<TimberType> _availableTimberTypes = [];
  bool _isLoading = false;
  String? _calculatedVolume;

  @override
  void initState() {
    super.initState();
    if (widget.load != null) {
      _titleController.text = widget.load!.title;
      _noteController.text = widget.load!.note ?? '';
      _loadExistingTrees();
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

  void _loadExistingTrees() {
    if (widget.load == null) return;

    _treeService.getTrees(widget.load!.id).listen((trees) {
      setState(() {
        _trees = trees;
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
            '${calculation.cubicFeet} cubic feet ${calculation.inches} inches';
      });
    } else {
      setState(() {
        _calculatedVolume = null;
      });
    }
  }

  Future<void> _addTree() async {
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

    // For new loads, add to local list (will be saved when Save Load is pressed)
    if (widget.load == null) {
      final calculation = HoppusService.calculate(
        length.toDouble(),
        circumference.toDouble(),
      );

      if (!calculation.isValid) {
        _showSnackBar('Invalid calculation', Colors.red);
        return;
      }

      setState(() {
        _trees.add(Tree(
          id: DateTime.now().millisecondsSinceEpoch.toString(), // Temporary ID
          timberTypeName: _selectedTimberType!,
          length: length,
          circumference: circumference,
          cubicFeet: calculation.cubicFeet!,
          inches: calculation.inches!,
        ));
        _clearTreeInputs();
      });
      _showSnackBar('Tree added', Colors.green);
    } else {
      // For existing loads, add to Firestore immediately
      final result = await _treeService.addTree(
        loadId: widget.load!.id,
        timberTypeName: _selectedTimberType!,
        length: length,
        circumference: circumference,
      );

      if (result['success'] == true) {
        // Update load totals
        await _loadService.updateLoadTotals(widget.load!.id);
        _clearTreeInputs();
        _showSnackBar('Tree added', Colors.green);
      } else {
        _showSnackBar(result['message'], Colors.red);
      }
    }
  }

  void _clearTreeInputs() {
    setState(() {
      _selectedTimberType = null;
      _lengthController.clear();
      _circumferenceController.clear();
      _calculatedVolume = null;
    });
  }

  Future<void> _deleteTree(Tree tree) async {
    if (widget.load == null) {
      // For new loads, remove from local list
      setState(() {
        _trees.removeWhere((t) => t.id == tree.id);
      });
      _showSnackBar('Tree removed', Colors.green);
    } else {
      // For existing loads, delete from Firestore
      final result = await _treeService.deleteTree(
        loadId: widget.load!.id,
        treeId: tree.id,
      );

      if (result['success'] == true) {
        // Update load totals
        await _loadService.updateLoadTotals(widget.load!.id);
        _showSnackBar('Tree deleted', Colors.green);
      } else {
        _showSnackBar(result['message'], Colors.red);
      }
    }
  }

  Future<void> _saveLoad() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_trees.isEmpty) {
      _showSnackBar('Please add at least one tree', Colors.red);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final userId = _authService.currentUser?.uid;
    if (userId == null) {
      _showSnackBar('User not authenticated', Colors.red);
      setState(() {
        _isLoading = false;
      });
      return;
    }

    if (widget.load == null) {
      // Create new load
      final createResult = await _loadService.createLoad(
        userId: userId,
        title: _titleController.text,
        note: _noteController.text.isEmpty ? null : _noteController.text,
      );

      if (createResult['success'] == true) {
        final loadId = createResult['id'];

        // Add all trees to the new load
        for (var tree in _trees) {
          await _treeService.addTree(
            loadId: loadId,
            timberTypeName: tree.timberTypeName,
            length: tree.length,
            circumference: tree.circumference,
          );
        }

        // Update totals
        await _loadService.updateLoadTotals(loadId);

        if (mounted) {
          Navigator.pop(context);
          _showSnackBar('Load created successfully', Colors.green);
        }
      } else {
        _showSnackBar(createResult['message'], Colors.red);
      }
    } else {
      // Update existing load
      final updateResult = await _loadService.updateLoad(
        id: widget.load!.id,
        title: _titleController.text,
        note: _noteController.text.isEmpty ? null : _noteController.text,
      );

      if (updateResult['success'] == true) {
        if (mounted) {
          Navigator.pop(context);
          _showSnackBar('Load updated successfully', Colors.green);
        }
      } else {
        _showSnackBar(updateResult['message'], Colors.red);
      }
    }

    setState(() {
      _isLoading = false;
    });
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

  Map<String, String> _calculateTotals() {
    final Map<String, Map<String, int>> totalsMap = {};

    for (var tree in _trees) {
      final typeName = tree.timberTypeName;

      if (!totalsMap.containsKey(typeName)) {
        totalsMap[typeName] = {'cubicFeet': 0, 'inches': 0};
      }

      totalsMap[typeName]!['cubicFeet'] =
          totalsMap[typeName]!['cubicFeet']! + tree.cubicFeet;
      totalsMap[typeName]!['inches'] =
          totalsMap[typeName]!['inches']! + tree.inches;

      // Handle inch overflow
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
    final isEditMode = widget.load != null;
    final totals = _calculateTotals();

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditMode ? 'Edit Load' : 'Create Load'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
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
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Title',
                        hintText: 'Enter load title',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a title';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Tree Input Section
                    Card(
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Add Tree',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 16),

                            // Timber Type Dropdown
                            DropdownButtonFormField<String>(
                              value: _selectedTimberType,
                              decoration: InputDecoration(
                                labelText: 'Select Type',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              items: _availableTimberTypes.map((type) {
                                return DropdownMenuItem(
                                  value: type.name,
                                  child: Text(type.name),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedTimberType = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),

                            // Length and Circumference
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _lengthController,
                                    decoration: InputDecoration(
                                      labelText: 'Length (ft)',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _circumferenceController,
                                    decoration: InputDecoration(
                                      labelText: 'Circumference (in)',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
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
                            const SizedBox(height: 12),

                            // Output Volume (read-only)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Output Volume',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _calculatedVolume ?? '-',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Add Button
                            ElevatedButton(
                              onPressed: _addTree,
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text('Add'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Added Trees List
                    if (_trees.isNotEmpty) ...[
                      Text(
                        'Added Trees (${_trees.length})',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 8),
                      ..._trees.map((tree) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.forest),
                              title: Text(tree.timberTypeName),
                              subtitle: Text(
                                'L: ${tree.length}ft, C: ${tree.circumference}in\n${tree.volumeString}',
                              ),
                              trailing: IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteTree(tree),
                              ),
                            ),
                          )),
                      const SizedBox(height: 16),
                    ],

                    // Totals by Timber Type
                    if (totals.isNotEmpty) ...[
                      Card(
                        elevation: 2,
                        color: Colors.blue.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Totals by Type',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              ...totals.entries.map((entry) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '${entry.key}: ${entry.value}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Note Field
                    TextFormField(
                      controller: _noteController,
                      decoration: InputDecoration(
                        labelText: 'Note (Optional)',
                        hintText: 'Add any notes',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),

            // Save Button at Bottom
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.shade300,
                    blurRadius: 4,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveLoad,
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
                    : Text(isEditMode ? 'Update Load' : 'Save Load'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
