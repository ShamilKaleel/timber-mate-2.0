import 'package:cloud_firestore/cloud_firestore.dart';

enum PricingCategoryCode {
  categoryA, // Circumference-based
  categoryB, // Length-based
  categoryC, // Combined (Length + Circumference)
}

enum EvaluationLogic {
  circumferenceOnly,
  lengthOnly,
  combined,
}

class PricingCategoryModel {
  final String categoryId;
  final String name;
  final PricingCategoryCode code;
  final String description;
  final EvaluationLogic evaluationLogic;

  const PricingCategoryModel({
    required this.categoryId,
    required this.name,
    required this.code,
    required this.description,
    required this.evaluationLogic,
  });

  // Convert from Firestore document
  factory PricingCategoryModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PricingCategoryModel(
      categoryId: doc.id,
      name: data['name'] ?? '',
      code: _codeFromString(data['code'] ?? ''),
      description: data['description'] ?? '',
      evaluationLogic: _logicFromString(data['evaluationLogic'] ?? ''),
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'code': _codeToString(code),
      'description': description,
      'evaluationLogic': _logicToString(evaluationLogic),
    };
  }

  // Create a copy with updated fields
  PricingCategoryModel copyWith({
    String? categoryId,
    String? name,
    PricingCategoryCode? code,
    String? description,
    EvaluationLogic? evaluationLogic,
  }) {
    return PricingCategoryModel(
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      code: code ?? this.code,
      description: description ?? this.description,
      evaluationLogic: evaluationLogic ?? this.evaluationLogic,
    );
  }

  // Helper methods for enum conversion
  static PricingCategoryCode _codeFromString(String code) {
    switch (code) {
      case 'CATEGORY_A':
        return PricingCategoryCode.categoryA;
      case 'CATEGORY_B':
        return PricingCategoryCode.categoryB;
      case 'CATEGORY_C':
        return PricingCategoryCode.categoryC;
      default:
        return PricingCategoryCode.categoryA;
    }
  }

  static String _codeToString(PricingCategoryCode code) {
    switch (code) {
      case PricingCategoryCode.categoryA:
        return 'CATEGORY_A';
      case PricingCategoryCode.categoryB:
        return 'CATEGORY_B';
      case PricingCategoryCode.categoryC:
        return 'CATEGORY_C';
    }
  }

  static EvaluationLogic _logicFromString(String logic) {
    switch (logic) {
      case 'circumference_only':
        return EvaluationLogic.circumferenceOnly;
      case 'length_only':
        return EvaluationLogic.lengthOnly;
      case 'combined':
        return EvaluationLogic.combined;
      default:
        return EvaluationLogic.circumferenceOnly;
    }
  }

  static String _logicToString(EvaluationLogic logic) {
    switch (logic) {
      case EvaluationLogic.circumferenceOnly:
        return 'circumference_only';
      case EvaluationLogic.lengthOnly:
        return 'length_only';
      case EvaluationLogic.combined:
        return 'combined';
    }
  }

  // Pre-defined categories (can be used to seed database)
  static List<PricingCategoryModel> get defaultCategories => [
        const PricingCategoryModel(
          categoryId: 'category_a',
          name: 'Circumference-Based Pricing',
          code: PricingCategoryCode.categoryA,
          description: 'Pricing depends only on circumference. Length changes do not affect price.',
          evaluationLogic: EvaluationLogic.circumferenceOnly,
        ),
        const PricingCategoryModel(
          categoryId: 'category_b',
          name: 'Length-Based Pricing',
          code: PricingCategoryCode.categoryB,
          description: 'Pricing depends only on length. Circumference changes do not affect price.',
          evaluationLogic: EvaluationLogic.lengthOnly,
        ),
        const PricingCategoryModel(
          categoryId: 'category_c',
          name: 'Combined Pricing',
          code: PricingCategoryCode.categoryC,
          description: 'Pricing depends on both length and circumference.',
          evaluationLogic: EvaluationLogic.combined,
        ),
      ];
}
