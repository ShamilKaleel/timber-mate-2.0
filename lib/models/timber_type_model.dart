import 'package:cloud_firestore/cloud_firestore.dart';

class TimberTypeModel {
  final String timberTypeId;
  final String name;
  final String description;
  final String pricingCategoryId;
  final double defaultPricePerCubicFoot;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const TimberTypeModel({
    required this.timberTypeId,
    required this.name,
    required this.description,
    required this.pricingCategoryId,
    required this.defaultPricePerCubicFoot,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  // Convert from Firestore document
  factory TimberTypeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TimberTypeModel(
      timberTypeId: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      pricingCategoryId: data['pricingCategoryId'] ?? '',
      defaultPricePerCubicFoot: (data['defaultPricePerCubicFoot'] ?? 0).toDouble(),
      isActive: data['isActive'] ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'pricingCategoryId': pricingCategoryId,
      'defaultPricePerCubicFoot': defaultPricePerCubicFoot,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Create a copy with updated fields
  TimberTypeModel copyWith({
    String? timberTypeId,
    String? name,
    String? description,
    String? pricingCategoryId,
    double? defaultPricePerCubicFoot,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TimberTypeModel(
      timberTypeId: timberTypeId ?? this.timberTypeId,
      name: name ?? this.name,
      description: description ?? this.description,
      pricingCategoryId: pricingCategoryId ?? this.pricingCategoryId,
      defaultPricePerCubicFoot: defaultPricePerCubicFoot ?? this.defaultPricePerCubicFoot,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Create an empty instance
  factory TimberTypeModel.empty() {
    return TimberTypeModel(
      timberTypeId: '',
      name: '',
      description: '',
      pricingCategoryId: '',
      defaultPricePerCubicFoot: 0,
      isActive: true,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}
