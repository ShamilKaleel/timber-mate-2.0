class Validators {
  static String? validateNumber(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }

    final number = double.tryParse(value.trim());
    if (number == null) {
      return 'Please enter a valid number for $fieldName';
    }

    if (number <= 0) {
      return '$fieldName must be greater than 0';
    }

    return null;
  }

  static String? validateLength(String? value) {
    return validateNumber(value, 'Length');
  }

  static String? validateCircumference(String? value) {
    return validateNumber(value, 'Circumference');
  }
}