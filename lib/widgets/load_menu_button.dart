import 'package:flutter/material.dart';
import '../models/load.dart';
import '../screens/pricing_screen.dart';

class LoadMenuButton extends StatelessWidget {
  final Load load;
  final VoidCallback onEdit;

  const LoadMenuButton({
    super.key,
    required this.load,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Colors.black87),
      onSelected: (value) {
        switch (value) {
          case 'pricing':
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PricingScreen(load: load),
              ),
            );
            break;
          case 'edit':
            onEdit();
            break;
          case 'duplicate':
            // TODO: Implement duplicate functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Duplicate load - Coming soon')),
            );
            break;
          case 'delete':
            // TODO: Implement delete functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Delete load - Coming soon')),
            );
            break;
          case 'share':
            // TODO: Implement share functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Share load - Coming soon')),
            );
            break;
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'pricing',
          child: Row(
            children: [
              Icon(Icons.attach_money, size: 20, color: Colors.green),
              SizedBox(width: 12),
              Text('Pricing'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, size: 20),
              SizedBox(width: 12),
              Text('Edit Load'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'duplicate',
          child: Row(
            children: [
              Icon(Icons.content_copy, size: 20),
              SizedBox(width: 12),
              Text('Duplicate Load'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, size: 20, color: Colors.red),
              SizedBox(width: 12),
              Text('Delete Load', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'share',
          child: Row(
            children: [
              Icon(Icons.share, size: 20),
              SizedBox(width: 12),
              Text('Share'),
            ],
          ),
        ),
      ],
    );
  }
}
