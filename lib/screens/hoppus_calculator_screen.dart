import 'package:flutter/material.dart';
import '../models/hoppus_calculation.dart';
import '../services/hoppus_service.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/input_field.dart';
import '../widgets/result_display.dart';

class HoppusCalculatorScreen extends StatefulWidget {
  const HoppusCalculatorScreen({super.key});

  @override
  State<HoppusCalculatorScreen> createState() => _HoppusCalculatorScreenState();
}

class _HoppusCalculatorScreenState extends State<HoppusCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lengthController = TextEditingController();
  final _circumferenceController = TextEditingController();
  final _authService = AuthService();

  HoppusCalculation _calculation = HoppusCalculation.empty();
  String? _lengthError;
  String? _circumferenceError;

  @override
  void dispose() {
    _lengthController.dispose();
    _circumferenceController.dispose();
    super.dispose();
  }

  void _calculate() {
    setState(() {
      _lengthError = Validators.validateLength(_lengthController.text);
      _circumferenceError = Validators.validateCircumference(_circumferenceController.text);
    });

    if (_lengthError != null || _circumferenceError != null) {
      setState(() {
        _calculation = HoppusCalculation.empty();
      });
      return;
    }

    final length = HoppusService.parseNumber(_lengthController.text);
    final circumference = HoppusService.parseNumber(_circumferenceController.text);

    if (length == null || circumference == null) {
      setState(() {
        _calculation = HoppusCalculation.error('Invalid input values');
      });
      return;
    }

    setState(() {
      _calculation = HoppusService.calculate(length, circumference);
    });
  }

  void _clearFields() {
    setState(() {
      _lengthController.clear();
      _circumferenceController.clear();
      _calculation = HoppusCalculation.empty();
      _lengthError = null;
      _circumferenceError = null;
    });
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _authService.signOut();
      // Navigation is handled by auth state listener in main.dart
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _authService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoppus Volume Calculator'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle),
            onSelected: (value) {
              if (value == 'logout') {
                _handleLogout();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Signed in as',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currentUser?.email ?? 'Unknown',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: 12),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Input Values',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      InputField(
                        label: 'Length (Feet)',
                        hint: 'Enter length in feet',
                        controller: _lengthController,
                        errorText: _lengthError,
                        validator: Validators.validateLength,
                      ),
                      const SizedBox(height: 20),
                      InputField(
                        label: 'Circumference (Inches)',
                        hint: 'Enter circumference in inches',
                        controller: _circumferenceController,
                        errorText: _circumferenceError,
                        validator: Validators.validateCircumference,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _calculate,
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Calculate',
                                style: TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton(
                            onPressed: _clearFields,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_calculation.errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error, color: Colors.red.shade600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _calculation.errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_calculation.hasResults) ...[
                ResultDisplay(calculation: _calculation),
              ],
              const SizedBox(height: 20),
              Card(
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'About Hoppus Volume',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'The Hoppus formula calculates timber volume using:\n'
                        'Volume = (Circumference ÷ 4)² × Length ÷ 144\n\n'
                        'This measurement is commonly used in forestry and timber trading.',
                        style: TextStyle(fontSize: 14, height: 1.4),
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