import 'package:flutter/material.dart';
import '../models/timber_type.dart';
import '../services/timber_type_service.dart';
import '../services/auth_service.dart';

class TimberTypesScreen extends StatefulWidget {
  const TimberTypesScreen({super.key});

  @override
  State<TimberTypesScreen> createState() => _TimberTypesScreenState();
}

class _TimberTypesScreenState extends State<TimberTypesScreen> {
  final _timberTypeService = TimberTypeService();
  final _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    final userId = _authService.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Timber Types'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: const Center(
          child: Text('Please login to view timber types'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timber Types'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: StreamBuilder<List<TimberType>>(
        stream: _timberTypeService.getTimberTypes(userId),
        builder: (context, snapshot) {
          // Loading state
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // Error state
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Error loading timber types',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      snapshot.error.toString(),
                      style: TextStyle(color: Colors.grey.shade600),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // Empty state
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.forest,
                      size: 80,
                      color: Colors.green.shade300,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'No Timber Types Yet',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Create your first timber type by tapping the + button below',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // List view
          final timberTypes = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: timberTypes.length,
            itemBuilder: (context, index) {
              final timberType = timberTypes[index];
              return _TimberTypeListItem(
                timberType: timberType,
                onTap: () => _showTimberTypeBottomSheet(
                  context: context,
                  timberType: timberType,
                  userId: userId,
                ),
                onToggleActive: () async {
                  final result = await _timberTypeService.toggleActiveStatus(
                    id: timberType.id,
                    currentStatus: timberType.isActive,
                  );
                  if (result['success'] == false && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result['message']),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTimberTypeBottomSheet(
          context: context,
          userId: userId,
        ),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showTimberTypeBottomSheet({
    required BuildContext context,
    TimberType? timberType,
    required String userId,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _TimberTypeBottomSheet(
          timberType: timberType,
          userId: userId,
        ),
      ),
    );
  }
}

class _TimberTypeListItem extends StatelessWidget {
  final TimberType timberType;
  final VoidCallback onTap;
  final VoidCallback onToggleActive;

  const _TimberTypeListItem({
    required this.timberType,
    required this.onTap,
    required this.onToggleActive,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: timberType.isActive ? 2 : 1,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: timberType.isActive
              ? Colors.green.shade100
              : Colors.grey.shade200,
          child: Icon(
            Icons.forest,
            color: timberType.isActive
                ? Colors.green.shade700
                : Colors.grey.shade500,
          ),
        ),
        title: Text(
          timberType.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: timberType.isActive ? Colors.black87 : Colors.grey.shade500,
          ),
        ),
        subtitle: Text(
          timberType.isActive ? 'Active' : 'Inactive',
          style: TextStyle(
            fontSize: 12,
            color: timberType.isActive
                ? Colors.green.shade600
                : Colors.grey.shade400,
          ),
        ),
        trailing: Switch(
          value: timberType.isActive,
          onChanged: (_) => onToggleActive(),
          activeColor: Colors.green,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _TimberTypeBottomSheet extends StatefulWidget {
  final TimberType? timberType;
  final String userId;

  const _TimberTypeBottomSheet({
    this.timberType,
    required this.userId,
  });

  @override
  State<_TimberTypeBottomSheet> createState() => _TimberTypeBottomSheetState();
}

class _TimberTypeBottomSheetState extends State<_TimberTypeBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _timberTypeService = TimberTypeService();
  bool _isActive = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.timberType != null) {
      _nameController.text = widget.timberType!.name;
      _isActive = widget.timberType!.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    Map<String, dynamic> result;
    if (widget.timberType == null) {
      // Create new
      result = await _timberTypeService.createTimberType(
        userId: widget.userId,
        name: _nameController.text,
        isActive: _isActive,
      );
    } else {
      // Update existing
      result = await _timberTypeService.updateTimberType(
        id: widget.timberType!.id,
        name: _nameController.text,
        isActive: _isActive,
        userId: widget.userId,
      );
    }

    setState(() {
      _isLoading = false;
    });

    if (!mounted) return;

    if (result['success'] == true) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.timberType != null;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEditMode ? 'Edit Timber Type' : 'Create Timber Type',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Timber Type Name',
                hintText: 'e.g., Teak, Mahogany, Oak',
                prefixIcon: const Icon(Icons.forest),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a timber type name';
                }
                return null;
              },
              textCapitalization: TextCapitalization.words,
              autofocus: !isEditMode,
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Active'),
              subtitle: Text(
                _isActive
                    ? 'This timber type is available for use'
                    : 'This timber type is currently inactive',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              value: _isActive,
              onChanged: (value) {
                setState(() {
                  _isActive = value;
                });
              },
              activeColor: Colors.green,
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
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
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Text(isEditMode ? 'Update' : 'Create'),
                  ),
                ),
              ],
            ),
            SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
          ],
        ),
      ),
    );
  }
}
