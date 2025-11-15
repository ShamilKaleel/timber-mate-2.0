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
            '${calculation.cubicFeet} cubic feet ${calculation.inches} inches';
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
      _showSnackBar('Please add at least one tree before completing the load', Colors.red);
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
      title: _titleController.text.isEmpty ? 'Untitled Load' : _titleController.text,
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
        appBar: AppBar(
          title: const Text('Create Load'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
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
                        onChanged: (value) {
                          // Auto-save title after typing
                          Future.delayed(const Duration(seconds: 1), () {
                            _updateLoadMetadata();
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Tree Input Section
                      Card(
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Timber Type Dropdown
                              DropdownButtonFormField<String>(
                                value: _selectedTimberType,
                                isDense: true,
                                menuMaxHeight: 200,
                                decoration: InputDecoration(
                                  labelText: 'Select Type',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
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
                              const SizedBox(height: 8),

                              // Length and Circumference
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _lengthController,
                                      decoration: InputDecoration(
                                        labelText: 'Length (ft)',
                                        isDense: true,
                                        contentPadding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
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
                                        isDense: true,
                                        contentPadding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      keyboardType: TextInputType.number,
                                      scrollPadding: EdgeInsets.only(
                                        bottom: MediaQuery.of(context).viewInsets.bottom + 70,
                                      ),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Output Volume (read-only)
                              Container(
                                padding: const EdgeInsets.all(8),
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
                              const SizedBox(height: 8),

                              // Add Button
                              ElevatedButton(
                                onPressed: _addTree,
                                style: ElevatedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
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
                              return Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.forest,
                                      size: 40,
                                      color: Colors.grey.shade400,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No trees added yet',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Fill in the measurements above and tap "Add" to begin',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }

                            final trees = snapshot.data!;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Added Trees (${trees.length})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                ...trees.map((tree) => Card(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      child: ListTile(
                                        leading: const Icon(Icons.forest),
                                        title: Text(tree.timberTypeName),
                                        subtitle: Text(
                                          'L: ${tree.length}ft, C: ${tree.circumference}in\n${tree.volumeString}',
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.delete,
                                              color: Colors.red),
                                          onPressed: () => _deleteTree(tree),
                                        ),
                                      ),
                                    )),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 16),

                      // Totals by Timber Type (StreamBuilder)
                      if (_currentLoadId != null)
                        StreamBuilder<Load?>(
                          stream: _loadService
                              .getLoads(_authService.currentUser!.uid)
                              .map((loads) => loads.firstWhere(
                                    (l) => l.id == _currentLoadId,
                                    orElse: () => loads.first,
                                  )),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData ||
                                snapshot.data!.totals.isEmpty) {
                              return const SizedBox.shrink();
                            }

                            final totals = snapshot.data!.totals;
                            return Card(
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
                                          padding:
                                              const EdgeInsets.only(bottom: 4),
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
                            );
                          },
                        ),
                      const SizedBox(height: 16),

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
                        onChanged: (value) {
                          // Auto-save note after typing
                          Future.delayed(const Duration(seconds: 1), () {
                            _updateLoadMetadata();
                          });
                        },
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
                        onPressed: (_treeCount > 0 && !_isLoading) ? _saveLoad : null,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation(Colors.white),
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
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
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
