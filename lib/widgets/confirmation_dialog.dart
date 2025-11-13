import 'package:flutter/material.dart';

/// Reusable confirmation dialog for destructive actions
///
/// Displays an AlertDialog with customizable title, message, and action buttons.
/// Typically used for delete confirmations or other actions requiring user confirmation.
///
/// Returns `true` if user confirms, `false` or `null` if user cancels.
///
/// Example usage:
/// ```dart
/// final confirmed = await showDialog<bool>(
///   context: context,
///   builder: (context) => ConfirmationDialog(
///     title: 'Delete Item',
///     message: 'Are you sure you want to delete this item?',
///     confirmText: 'Delete',
///     confirmColor: Colors.red,
///   ),
/// );
///
/// if (confirmed == true) {
///   // Perform delete action
/// }
/// ```
class ConfirmationDialog extends StatelessWidget {
  /// Dialog title text
  final String title;

  /// Dialog message/content text
  final String message;

  /// Text for confirmation button (default: 'Confirm')
  final String confirmText;

  /// Text for cancel button (default: 'Cancel')
  final String cancelText;

  /// Color for confirmation button (default: red for destructive actions)
  final Color? confirmColor;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.confirmColor,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        // Cancel button
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelText),
        ),
        // Confirm button (destructive action)
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: confirmColor ?? Colors.red.shade700,
          ),
          child: Text(confirmText),
        ),
      ],
    );
  }
}
