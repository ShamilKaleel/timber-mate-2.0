import 'package:cloud_firestore/cloud_firestore.dart';

class PriceRuleModel {
  final String ruleId;
  final double? minCircumference; // null if not used (for Category B)
  final double? maxCircumference; // null if not used (for Category B)
  final double? minLength; // null if not used (for Category A)
  final double? maxLength; // null if not used (for Category A)
  final double pricePerCubicFoot;
  final int priority; // Higher number = higher priority for overlapping ranges
  final DateTime createdAt;

  const PriceRuleModel({
    required this.ruleId,
    this.minCircumference,
    this.maxCircumference,
    this.minLength,
    this.maxLength,
    required this.pricePerCubicFoot,
    this.priority = 0,
    required this.createdAt,
  });

  // Convert from Firestore document
  factory PriceRuleModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PriceRuleModel(
      ruleId: doc.id,
      minCircumference: data['minCircumference']?.toDouble(),
      maxCircumference: data['maxCircumference']?.toDouble(),
      minLength: data['minLength']?.toDouble(),
      maxLength: data['maxLength']?.toDouble(),
      pricePerCubicFoot: (data['pricePerCubicFoot'] ?? 0).toDouble(),
      priority: data['priority'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'minCircumference': minCircumference,
      'maxCircumference': maxCircumference,
      'minLength': minLength,
      'maxLength': maxLength,
      'pricePerCubicFoot': pricePerCubicFoot,
      'priority': priority,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  // Create a copy with updated fields
  PriceRuleModel copyWith({
    String? ruleId,
    double? minCircumference,
    double? maxCircumference,
    double? minLength,
    double? maxLength,
    double? pricePerCubicFoot,
    int? priority,
    DateTime? createdAt,
  }) {
    return PriceRuleModel(
      ruleId: ruleId ?? this.ruleId,
      minCircumference: minCircumference ?? this.minCircumference,
      maxCircumference: maxCircumference ?? this.maxCircumference,
      minLength: minLength ?? this.minLength,
      maxLength: maxLength ?? this.maxLength,
      pricePerCubicFoot: pricePerCubicFoot ?? this.pricePerCubicFoot,
      priority: priority ?? this.priority,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // Check if measurements match this rule
  bool matches({
    required double circumferenceInches,
    required double lengthFeet,
    required bool checkCircumference,
    required bool checkLength,
  }) {
    // Check circumference range (for Category A and C)
    if (checkCircumference) {
      if (minCircumference != null && circumferenceInches < minCircumference!) {
        return false;
      }
      if (maxCircumference != null && circumferenceInches > maxCircumference!) {
        return false;
      }
    }

    // Check length range (for Category B and C)
    if (checkLength) {
      if (minLength != null && lengthFeet < minLength!) {
        return false;
      }
      if (maxLength != null && lengthFeet > maxLength!) {
        return false;
      }
    }

    return true;
  }

  // Get human-readable description of the rule
  String get description {
    final List<String> parts = [];

    if (minCircumference != null || maxCircumference != null) {
      String circRange = 'Circumference: ';
      if (minCircumference != null && maxCircumference != null) {
        circRange += '${minCircumference!.toStringAsFixed(0)}-${maxCircumference!.toStringAsFixed(0)}" ';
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
