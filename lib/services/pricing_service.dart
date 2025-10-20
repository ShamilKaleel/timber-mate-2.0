import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/timber_type_model.dart';
import '../models/pricing_category_model.dart';
import '../models/price_rule_model.dart';
import '../models/price_override_model.dart';
import '../models/tree_model.dart';
import '../services/hoppus_service.dart';

class PricingResult {
  final double pricePerCubicFoot;
  final PriceSource source;
  final String? appliedRuleId;

  const PricingResult({
    required this.pricePerCubicFoot,
    required this.source,
    this.appliedRuleId,
  });
}

class PricingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Calculate tree price with all pricing logic
  Future<PricingResult> calculateTreePrice({
    required TimberTypeModel timberType,
    required double lengthFeet,
    required double circumferenceInches,
    List<PriceOverrideModel>? priceOverrides,
  }) async {
    // Step 1: Check for price override first (highest priority)
    if (priceOverrides != null) {
      final override = priceOverrides.firstWhere(
        (o) => o.timberTypeId == timberType.timberTypeId,
        orElse: () => PriceOverrideModel(
          overrideId: '',
          timberTypeId: '',
          timberTypeName: '',
          createdAt: DateTime.now(),
          createdBy: '',
        ),
      );

      if (override.timberTypeId.isNotEmpty) {
        final overridePrice = override.getPriceForMeasurements(
          circumferenceInches: circumferenceInches,
          lengthFeet: lengthFeet,
        );

        if (overridePrice != null) {
          return PricingResult(
            pricePerCubicFoot: overridePrice,
            source: PriceSource.loadOverride,
          );
        }
      }
    }

    // Step 2: Try to find matching price rule
    try {
      final priceRule = await findMatchingPriceRule(
        timberTypeId: timberType.timberTypeId,
        pricingCategoryId: timberType.pricingCategoryId,
        lengthFeet: lengthFeet,
        circumferenceInches: circumferenceInches,
      );

      if (priceRule != null) {
        return PricingResult(
          pricePerCubicFoot: priceRule.pricePerCubicFoot,
          source: PriceSource.ruleBased,
          appliedRuleId: priceRule.ruleId,
        );
      }
    } catch (e) {
      // If rule lookup fails, fall through to default price
    }

    // Step 3: Use default price (fallback)
    return PricingResult(
      pricePerCubicFoot: timberType.defaultPricePerCubicFoot,
      source: PriceSource.defaultPrice,
    );
  }

  // Find matching price rule based on pricing category logic
  Future<PriceRuleModel?> findMatchingPriceRule({
    required String timberTypeId,
    required String pricingCategoryId,
    required double lengthFeet,
    required double circumferenceInches,
  }) async {
    try {
      // Get pricing category to determine logic
      final categoryDoc =
          await _firestore.collection('pricing_categories').doc(pricingCategoryId).get();

      if (!categoryDoc.exists) return null;

      final category = PricingCategoryModel.fromFirestore(categoryDoc);

      // Get all price rules for this timber type
      final rulesSnapshot = await _firestore
          .collection('timber_types')
          .doc(timberTypeId)
          .collection('price_rules')
          .orderBy('priority', descending: true) // Higher priority first
          .get();

      final rules = rulesSnapshot.docs.map((doc) => PriceRuleModel.fromFirestore(doc)).toList();

      // Find matching rule based on category logic
      for (final rule in rules) {
        final bool checkCircumference =
            category.evaluationLogic == EvaluationLogic.circumferenceOnly ||
                category.evaluationLogic == EvaluationLogic.combined;

        final bool checkLength = category.evaluationLogic == EvaluationLogic.lengthOnly ||
            category.evaluationLogic == EvaluationLogic.combined;

        if (rule.matches(
          circumferenceInches: circumferenceInches,
          lengthFeet: lengthFeet,
          checkCircumference: checkCircumference,
          checkLength: checkLength,
        )) {
          return rule;
        }
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  // Create a tree with calculated volume and pricing
  Future<TreeModel> createTreeWithCalculations({
    required int treeNumber,
    required TimberTypeModel timberType,
    required double lengthFeet,
    required double circumferenceInches,
    List<PriceOverrideModel>? priceOverrides,
  }) async {
    // Calculate volume using Hoppus formula
    final volumeCalculation = HoppusService.calculate(lengthFeet, circumferenceInches);

    if (!volumeCalculation.isValid) {
      throw Exception(volumeCalculation.errorMessage ?? 'Invalid calculation');
    }

    // Determine price
    final pricingResult = await calculateTreePrice(
      timberType: timberType,
      lengthFeet: lengthFeet,
      circumferenceInches: circumferenceInches,
      priceOverrides: priceOverrides,
    );

    // Calculate total price
    final totalPrice = volumeCalculation.cubicFeet! * pricingResult.pricePerCubicFoot;

    final now = DateTime.now();

    return TreeModel(
      treeId: '', // Will be set by Firestore
      treeNumber: treeNumber,
      timberTypeId: timberType.timberTypeId,
      timberTypeName: timberType.name,
      lengthFeet: lengthFeet,
      circumferenceInches: circumferenceInches,
      volumeHoppusFeet: volumeCalculation.volumeHoppusFeet!,
      volumeCubicFeet: volumeCalculation.cubicFeet!,
      volumeInches: volumeCalculation.inches!,
      pricePerCubicFoot: pricingResult.pricePerCubicFoot,
      totalPrice: totalPrice,
      priceSource: pricingResult.source,
      appliedRuleId: pricingResult.appliedRuleId,
      createdAt: now,
      updatedAt: now,
    );
  }

  // Calculate load totals from list of trees
  Map<String, double> calculateLoadTotals(List<TreeModel> trees) {
    double totalVolumeCubicFeet = 0;
    double totalVolumeInches = 0;
    double totalPrice = 0;

    for (final tree in trees) {
      totalVolumeCubicFeet += tree.volumeCubicFeet;
      totalVolumeInches += tree.volumeInches;
      totalPrice += tree.totalPrice;
    }

    // Handle inch overflow (every 12 inches = 1 cubic foot)
    final additionalCubicFeet = (totalVolumeInches / 12).floor();
    totalVolumeCubicFeet += additionalCubicFeet;
    totalVolumeInches = totalVolumeInches % 12;

    return {
      'totalVolumeCubicFeet': totalVolumeCubicFeet,
      'totalVolumeInches': totalVolumeInches,
      'totalPrice': totalPrice,
    };
  }
}
