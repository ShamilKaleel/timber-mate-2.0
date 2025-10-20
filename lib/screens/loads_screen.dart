import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/load.dart';
import '../services/load_service.dart';
import '../services/auth_service.dart';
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
      body: StreamBuilder<List<Load>>(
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

          // List view
          final loads = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: loads.length,
            itemBuilder: (context, index) {
              final load = loads[index];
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
              );
            },
          );
        },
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

  const _LoadListItem({
    required this.load,
    required this.onTap,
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
        trailing: Container(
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
