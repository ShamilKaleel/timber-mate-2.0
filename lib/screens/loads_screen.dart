import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/load.dart';
import '../services/load_service.dart';
import '../services/auth_service.dart';
import '../widgets/confirmation_dialog.dart';
import 'load_view_screen.dart';
import 'load_form_screen.dart';

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key});

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  final _loadService = LoadService();
  final _authService = AuthService();
  String _statusFilter = 'completed'; // 'draft' or 'completed'

  List<Load> _filterLoads(List<Load> loads) {
    return loads.where((load) => load.status == _statusFilter).toList();
  }

  Future<void> _handleDeleteLoad(BuildContext context, Load load) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: 'Delete Load',
        message:
            'Are you sure you want to delete "${load.title}"? This action cannot be undone.',
        confirmText: 'Delete',
        cancelText: 'Cancel',
        confirmColor: Colors.red.shade700,
      ),
    );

    // If user didn't confirm, return early
    if (confirmed != true) return;

    // Show loading indicator
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Deleting load...'),
          duration: Duration(seconds: 1),
        ),
      );
    }

    // Perform delete
    final result = await _loadService.deleteLoad(load.id);

    // Show result feedback
    if (context.mounted) {
      final snackBar = SnackBar(
        content: Text(result['message']),
        backgroundColor:
            result['success'] ? Colors.green.shade700 : Colors.red.shade700,
        duration: const Duration(seconds: 3),
      );
      ScaffoldMessenger.of(context).showSnackBar(snackBar);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = _authService.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Loads'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: const Center(
          child: Text('Please login to view loads'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Loads'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          // Status Filter
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'completed',
                  label: Text('Completed'),
                  icon: Icon(Icons.check_circle),
                ),
                ButtonSegment(
                  value: 'draft',
                  label: Text('Draft'),
                  icon: Icon(Icons.edit_note),
                ),
              ],
              selected: {_statusFilter},
              onSelectionChanged: (Set<String> newSelection) {
                setState(() {
                  _statusFilter = newSelection.first;
                });
              },
            ),
          ),
          const Divider(height: 1),
          // Loads List
          Expanded(
            child: StreamBuilder<List<Load>>(
        stream: _loadService.getLoads(userId),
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
                      'Error loading loads',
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
                      Icons.inventory_2,
                      size: 80,
                      color: Colors.blue.shade300,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'No Loads Yet',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Create your first load by tapping the + button below',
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

          // List view with filtered loads
          final allLoads = snapshot.data!;
          final filteredLoads = _filterLoads(allLoads);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Count display
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Text(
                  'Showing ${filteredLoads.length} of ${allLoads.length} loads',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // Filtered list
              Expanded(
                child: filteredLoads.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.filter_alt_off,
                                size: 64,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No ${_statusFilter == 'draft' ? 'Draft' : 'Completed'} Loads',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade700,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Try selecting a different filter',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8.0),
                        itemCount: filteredLoads.length,
                        itemBuilder: (context, index) {
                          final load = filteredLoads[index];
                          return _LoadListItem(
                            load: load,
                            onTap: () {
                              // Navigate to load view screen
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => LoadViewScreen(load: load),
                                ),
                              );
                            },
                            onDelete: load.status == 'draft'
                                ? () => _handleDeleteLoad(context, load)
                                : null,
                          );
                        },
                      ),
              ),
            ],
          );
        },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // Navigate to load form screen for creating
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const LoadFormScreen(),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _LoadListItem extends StatelessWidget {
  final Load load;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _LoadListItem({
    required this.load,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy');
    final isDraft = load.status == 'draft';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 2,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isDraft ? Colors.orange.shade100 : Colors.green.shade100,
          child: Icon(
            Icons.inventory_2,
            color: isDraft ? Colors.orange.shade700 : Colors.green.shade700,
          ),
        ),
        title: Text(
          load.title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              dateFormat.format(load.date),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            if (load.totals.isNotEmpty) ...[
              const SizedBox(height: 4),
              ...load.totals.entries.map((entry) => Text(
                '${entry.key}: ${entry.value}',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade700,
                ),
              )),
            ],
          ],
        ),
        trailing: isDraft && onDelete != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.orange.shade200,
                      ),
                    ),
                    child: Text(
                      'Draft',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Delete button
                  IconButton(
                    icon: const Icon(Icons.delete, size: 20),
                    color: Colors.red.shade700,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    onPressed: onDelete,
                    tooltip: 'Delete draft',
                  ),
                ],
              )
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDraft ? Colors.orange.shade50 : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDraft ? Colors.orange.shade200 : Colors.green.shade200,
                  ),
                ),
                child: Text(
                  isDraft ? 'Draft' : 'Completed',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDraft ? Colors.orange.shade700 : Colors.green.shade700,
                  ),
                ),
              ),
        onTap: onTap,
      ),
    );
  }
}
