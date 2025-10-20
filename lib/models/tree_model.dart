import 'package:cloud_firestore/cloud_firestore.dart';

enum PriceSource {
  defaultPrice,
  ruleBased,
  loadOverride,
}

class TreeModel {
  final String treeId;
  final int treeNumber; // Sequence number within load (1, 2, 3...)
  final String timberTypeId;
  final String timberTypeName; // Denormalized for easy display

  // Input measurements
  final double lengthFeet;
  final double circumferenceInches;

  // Calculated volume (from Hoppus formula)
  final double volumeHoppusFeet; // Exact decimal value (e.g., 6.9444)
  final int volumeCubicFeet; // Whole cubic feet (e.g., 6)
  final int volumeInches; // Remaining inches (e.g., 11)

  // Pricing information
  final double pricePerCubicFoot; // Actual price applied
  final double totalPrice; // Final calculated price
  final PriceSource priceSource; // Where the price came from
  final String? appliedRuleId; // If rule-based, which rule was used

  final DateTime createdAt;
  final DateTime updatedAt;

  const TreeModel({
    required this.treeId,
    required this.treeNumber,
    required this.timberTypeId,
    required this.timberTypeName,
    required this.lengthFeet,
    required this.circumferenceInches,
    required this.volumeHoppusFeet,
    required this.volumeCubicFeet,
    required this.volumeInches,
    required this.pricePerCubicFoot,
    required this.totalPrice,
    required this.priceSource,
    this.appliedRuleId,
    required this.createdAt,
    required this.updatedAt,
  });

  // Convert from Firestore document
  factory TreeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TreeModel(
      treeId: doc.id,
      treeNumber: data['treeNumber'] ?? 0,
      timberTypeId: data['timberTypeId'] ?? '',
      timberTypeName: data['timberTypeName'] ?? '',
      lengthFeet: (data['lengthFeet'] ?? 0).toDouble(),
      circumferenceInches: (data['circumferenceInches'] ?? 0).toDouble(),
      volumeHoppusFeet: (data['volumeHoppusFeet'] ?? 0).toDouble(),
      volumeCubicFeet: data['volumeCubicFeet'] ?? 0,
      volumeInches: data['volumeInches'] ?? 0,
      pricePerCubicFoot: (data['pricePerCubicFoot'] ?? 0).toDouble(),
      totalPrice: (data['totalPrice'] ?? 0).toDouble(),
      priceSource: _priceSourceFromString(data['priceSource'] ?? 'default'),
      appliedRuleId: data['appliedRuleId'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'treeNumber': treeNumber,
      'timberTypeId': timberTypeId,
      'timberTypeName': timberTypeName,
      'lengthFeet': lengthFeet,
      'circumferenceInches': circumferenceInches,
      'volumeHoppusFeet': volumeHoppusFeet,
      'volumeCubicFeet': volumeCubicFeet,
      'volumeInches': volumeInches,
      'pricePerCubicFoot': pricePerCubicFoot,
      'totalPrice': totalPrice,
      'priceSource': _priceSourceToString(priceSource),
      'appliedRuleId': appliedRuleId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Create a copy with updated fields
  TreeModel copyWith({
    String? treeId,
    int? treeNumber,
    String? timberTypeId,
    String? timberTypeName,
    double? lengthFeet,
    double? circumferenceInches,
    double? volumeHoppusFeet,
    int? volumeCubicFeet,
    int? volumeInches,
    double? pricePerCubicFoot,
    double? totalPrice,
    PriceSource? priceSource,
    String? appliedRuleId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TreeModel(
      treeId: treeId ?? this.treeId,
      treeNumber: treeNumber ?? this.treeNumber,
      timberTypeId: timberTypeId ?? this.timberTypeId,
      timberTypeName: timberTypeName ?? this.timberTypeName,
      lengthFeet: lengthFeet ?? this.lengthFeet,
      circumferenceInches: circumferenceInches ?? this.circumferenceInches,
      volumeHoppusFeet: volumeHoppusFeet ?? this.volumeHoppusFeet,
      volumeCubicFeet: volumeCubicFeet ?? this.volumeCubicFeet,
      volumeInches: volumeInches ?? this.volumeInches,
      pricePerCubicFoot: pricePerCubicFoot ?? this.pricePerCubicFoot,
      totalPrice: totalPrice ?? this.totalPrice,
      priceSource: priceSource ?? this.priceSource,
      appliedRuleId: appliedRuleId ?? this.appliedRuleId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Helper methods for PriceSource enum conversion
  static PriceSource _priceSourceFromString(String source) {
    switch (source) {
      case 'default':
        return PriceSource.defaultPrice;
      case 'rule_based':
        return PriceSource.ruleBased;
      case 'load_override':
        return PriceSource.loadOverride;
      default:
        return PriceSource.defaultPrice;
    }
  }

  static String _priceSourceToString(PriceSource source) {
    switch (source) {
      case PriceSource.defaultPrice:
        return 'default';
      case PriceSource.ruleBased:
        return 'rule_based';
      case PriceSource.loadOverride:
        return 'load_override';
    }
  }

  // Get human-readable price source description
  String get priceSourceDescription {
    switch (priceSource) {
      case PriceSource.defaultPrice:
        return 'Default Price';
      case PriceSource.ruleBased:
        return 'Rule-Based Price';
      case PriceSource.loadOverride:
        return 'Custom Override';
    }
  }

  // Get formatted volume display (e.g., "6 ft³ 11 in")
  String get volumeDisplay => '$volumeCubicFeet ft³ $volumeInches in';
}
