import 'package:cloud_firestore/cloud_firestore.dart';

class CustomRule {
  final double? minCircumference;
  final double? maxCircumference;
  final double? minLength;
  final double? maxLength;
  final double pricePerCubicFoot;

  const CustomRule({
    this.minCircumference,
    this.maxCircumference,
    this.minLength,
    this.maxLength,
    required this.pricePerCubicFoot,
  });

  // Convert from map
  factory CustomRule.fromMap(Map<String, dynamic> data) {
    return CustomRule(
      minCircumference: data['minCircumference']?.toDouble(),
      maxCircumference: data['maxCircumference']?.toDouble(),
      minLength: data['minLength']?.toDouble(),
      maxLength: data['maxLength']?.toDouble(),
      pricePerCubicFoot: (data['pricePerCubicFoot'] ?? 0).toDouble(),
    );
  }

  // Convert to map
  Map<String, dynamic> toMap() {
    return {
      'minCircumference': minCircumference,
      'maxCircumference': maxCircumference,
      'minLength': minLength,
      'maxLength': maxLength,
      'pricePerCubicFoot': pricePerCubicFoot,
    };
  }

  // Check if measurements match this custom rule
  bool matches({
    required double circumferenceInches,
    required double lengthFeet,
  }) {
    // Check circumference range
    if (minCircumference != null && circumferenceInches < minCircumference!) {
      return false;
    }
    if (maxCircumference != null && circumferenceInches > maxCircumference!) {
      return false;
    }

    // Check length range
    if (minLength != null && lengthFeet < minLength!) {
      return false;
    }
    if (maxLength != null && lengthFeet > maxLength!) {
      return false;
    }

    return true;
  }

  // Get human-readable description
  String get description {
    final List<String> parts = [];

    if (minCircumference != null || maxCircumference != null) {
      String circRange = 'Circumference: ';
      if (minCircumference != null && maxCircumference != null) {
        circRange += '${minCircumference!.toStringAsFixed(0)}-${maxCircumference!.toStringAsFixed(0)}"';
      } else if (minCircumference != null) {
        circRange += '≥ ${minCircumference!.toStringAsFixed(0)}"';
      } else {
        circRange += '≤ ${maxCircumference!.toStringAsFixed(0)}"';
      }
      parts.add(circRange);
    }

    if (minLength != null || maxLength != null) {
      String lengthRange = 'Length: ';
      if (minLength != null && maxLength != null) {
        lengthRange += '${minLength!.toStringAsFixed(0)}-${maxLength!.toStringAsFixed(0)}\'';
      } else if (minLength != null) {
        lengthRange += '≥ ${minLength!.toStringAsFixed(0)}\'';
      } else {
        lengthRange += '≤ ${maxLength!.toStringAsFixed(0)}\'';
      }
      parts.add(lengthRange);
    }

    parts.add('\$${pricePerCubicFoot.toStringAsFixed(2)}/ft³');

    return parts.join(' | ');
  }
}

class PriceOverrideModel {
  final String overrideId;
  final String timberTypeId;
  final String timberTypeName; // Denormalized for display

  // Simple flat override (applies to all trees of this type in the load)
  final double? overridePricePerCubicFoot;
  final String? reason;

  // OR custom rules (specific ranges for this load only)
  final List<CustomRule>? customRules;

  final DateTime createdAt;
  final String createdBy; // userId

  const PriceOverrideModel({
    required this.overrideId,
    required this.timberTypeId,
    required this.timberTypeName,
    this.overridePricePerCubicFoot,
    this.reason,
    this.customRules,
    required this.createdAt,
    required this.createdBy,
  });

  // Convert from Firestore document
  factory PriceOverrideModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    List<CustomRule>? rules;
    if (data['customRules'] != null) {
      rules = (data['customRules'] as List)
          .map((ruleData) => CustomRule.fromMap(ruleData as Map<String, dynamic>))
          .toList();
    }

    return PriceOverrideModel(
      overrideId: doc.id,
      timberTypeId: data['timberTypeId'] ?? '',
      timberTypeName: data['timberTypeName'] ?? '',
      overridePricePerCubicFoot: data['overridePricePerCubicFoot']?.toDouble(),
      reason: data['reason'],
      customRules: rules,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: data['createdBy'] ?? '',
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'timberTypeId': timberTypeId,
      'timberTypeName': timberTypeName,
      'overridePricePerCubicFoot': overridePricePerCubicFoot,
      'reason': reason,
      'customRules': customRules?.map((rule) => rule.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  // Create a copy with updated fields
  PriceOverrideModel copyWith({
    String? overrideId,
    String? timberTypeId,
    String? timberTypeName,
    double? overridePricePerCubicFoot,
    String? reason,
    List<CustomRule>? customRules,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return PriceOverrideModel(
      overrideId: overrideId ?? this.overrideId,
      timberTypeId: timberTypeId ?? this.timberTypeId,
      timberTypeName: timberTypeName ?? this.timberTypeName,
      overridePricePerCubicFoot: overridePricePerCubicFoot ?? this.overridePricePerCubicFoot,
      reason: reason ?? this.reason,
      customRules: customRules ?? this.customRules,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  // Check if this override has a simple flat price (not custom rules)
  bool get hasFlatOverride => overridePricePerCubicFoot != null;

  // Check if this override has custom rules
  bool get hasCustomRules => customRules != null && customRules!.isNotEmpty;

  // Find matching custom rule for given measurements
  CustomRule? findMatchingRule({
    required double circumferenceInches,
    required double lengthFeet,
  }) {
    if (!hasCustomRules) return null;

    for (final rule in customRules!) {
      if (rule.matches(
        circumferenceInches: circumferenceInches,
        lengthFeet: lengthFeet,
      )) {
        return rule;
      }
    }

    return null;
  }

  // Get the applicable price for given measurements
  double? getPriceForMeasurements({
    required double circumferenceInches,
    required double lengthFeet,
  }) {
    // First check for flat override
    if (hasFlatOverride) {
      return overridePricePerCubicFoot;
    }

    // Then check custom rules
    final matchingRule = findMatchingRule(
      circumferenceInches: circumferenceInches,
      lengthFeet: lengthFeet,
    );

    return matchingRule?.pricePerCubicFoot;
  }
}
