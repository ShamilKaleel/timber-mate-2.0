import 'package:flutter/material.dart';

class LoadsListScreen extends StatelessWidget {
  const LoadsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Loads'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: const Center(
        child: Text('Loads List - Coming Soon'),
      ),
    );
  }
}
