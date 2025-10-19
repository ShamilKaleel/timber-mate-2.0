class HoppusCalculation {
  final double? lengthFeet;
  final double? circumferenceInches;
  final double? volumeHoppusFeet;
  final int? cubicFeet;
  final int? inches;
  final bool isValid;
  final String? errorMessage;

  const HoppusCalculation({
    this.lengthFeet,
    this.circumferenceInches,
    this.volumeHoppusFeet,
    this.cubicFeet,
    this.inches,
    this.isValid = false,
    this.errorMessage,
  });

  HoppusCalculation.empty()
      : lengthFeet = null,
        circumferenceInches = null,
        volumeHoppusFeet = null,
        cubicFeet = null,
        inches = null,
        isValid = false,
        errorMessage = null;

  HoppusCalculation.error(String message)
      : lengthFeet = null,
        circumferenceInches = null,
        volumeHoppusFeet = null,
        cubicFeet = null,
        inches = null,
        isValid = false,
        errorMessage = message;

  HoppusCalculation copyWith({
    double? lengthFeet,
    double? circumferenceInches,
    double? volumeHoppusFeet,
    int? cubicFeet,
    int? inches,
    bool? isValid,
    String? errorMessage,
  }) {
    return HoppusCalculation(
      lengthFeet: lengthFeet ?? this.lengthFeet,
      circumferenceInches: circumferenceInches ?? this.circumferenceInches,
      volumeHoppusFeet: volumeHoppusFeet ?? this.volumeHoppusFeet,
      cubicFeet: cubicFeet ?? this.cubicFeet,
      inches: inches ?? this.inches,
      isValid: isValid ?? this.isValid,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  bool get hasResults => isValid && cubicFeet != null && inches != null;
}