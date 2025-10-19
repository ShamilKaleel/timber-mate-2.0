import '../models/hoppus_calculation.dart';

class HoppusService {
  static HoppusCalculation calculate(double lengthFeet, double circumferenceInches) {
    try {
      if (lengthFeet <= 0) {
        return HoppusCalculation.error('Length must be greater than 0');
      }

      if (circumferenceInches <= 0) {
        return HoppusCalculation.error('Circumference must be greater than 0');
      }

      final quarterGirth = circumferenceInches / 4;
      final volumeHoppusFeet = (quarterGirth * quarterGirth * lengthFeet) / 144;

      final cubicFeet = volumeHoppusFeet.floor();
      final remainingVolume = volumeHoppusFeet - cubicFeet;
      final inches = (remainingVolume * 12).floor();

      return HoppusCalculation(
        lengthFeet: lengthFeet,
        circumferenceInches: circumferenceInches,
        volumeHoppusFeet: volumeHoppusFeet,
        cubicFeet: cubicFeet,
        inches: inches,
        isValid: true,
      );
    } catch (e) {
      return HoppusCalculation.error('Calculation error: ${e.toString()}');
    }
  }

  static bool isValidNumber(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    final number = double.tryParse(value.trim());
    return number != null && number > 0;
  }

  static double? parseNumber(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return double.tryParse(value.trim());
  }
}