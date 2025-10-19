import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/auth_button.dart';
import '../widgets/input_field.dart';
import '../utils/validators.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _authService = AuthService();

  bool _isLoading = false;
  bool _emailSent = false;
  String? _emailError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    setState(() {
      _emailError = Validators.validateEmail(_emailController.text);
    });

    if (_emailError != null) {
      return;
    }

    setState(() => _isLoading = true);

    final result =
        await _authService.sendPasswordResetEmail(_emailController.text);

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result['success']) {
      setState(() => _emailSent = true);
      _showSuccess(result['message']);
    } else {
      _showError(result['message']);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reset Password'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Icon
                  Icon(
                    Icons.lock_reset,
                    size: 80,
                    color: Theme.of(context).primaryColor,
                  ),
                  const SizedBox(height: 24),

                  // Title
                  Text(
                    'Forgot Password?',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),

                  // Description
                  Text(
                    _emailSent
                        ? 'Check your email for a link to reset your password. If it doesn\'t appear within a few minutes, check your spam folder.'
                        : 'Enter your email address and we\'ll send you a link to reset your password.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.grey.shade600,
                          height: 1.5,
                        ),
                  ),
                  const SizedBox(height: 40),

                  if (!_emailSent) ...[
                    // Email Field
                    InputField(
                      label: 'Email',
                      hint: 'Enter your email',
                      controller: _emailController,
                      errorText: _emailError,
                      validator: Validators.validateEmail,
                    ),
                    const SizedBox(height: 24),

                    // Send Reset Email Button
                    AuthButton(
                      text: 'Send Reset Link',
                      onPressed: _sendResetEmail,
                      isLoading: _isLoading,
                    ),
                  ] else ...[
                    // Success Icon
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        size: 64,
                        color: Colors.green.shade600,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Resend Button
                    AuthButton(
                      text: 'Resend Email',
                      onPressed: _sendResetEmail,
                      isLoading: _isLoading,
                      isOutlined: true,
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Back to Login
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Back to Sign In',
                      style: TextStyle(
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
