import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/timber_type_model.dart';
import '../models/price_rule_model.dart';
import '../models/pricing_category_model.dart';

class TimberTypeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get all active timber types
  Stream<List<TimberTypeModel>> getActiveTimberTypes() {
    return _firestore
        .collection('timber_types')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final types = snapshot.docs
          .map((doc) => TimberTypeModel.fromFirestore(doc))
          .toList();
      // Sort in memory instead of using Firestore orderBy to avoid composite index
      types.sort((a, b) => a.name.compareTo(b.name));
      return types;
    });
  }

  // Get single timber type
  Future<TimberTypeModel?> getTimberType(String timberTypeId) async {
    final doc = await _firestore.collection('timber_types').doc(timberTypeId).get();
    if (!doc.exists) return null;
    return TimberTypeModel.fromFirestore(doc);
  }

  // Create new timber type
  Future<String> createTimberType(TimberTypeModel timberType) async {
    final docRef = await _firestore.collection('timber_types').add(timberType.toFirestore());
    return docRef.id;
  }

  // Update timber type
  Future<void> updateTimberType(TimberTypeModel timberType) async {
    await _firestore
        .collection('timber_types')
        .doc(timberType.timberTypeId)
        .update(timberType.copyWith(updatedAt: DateTime.now()).toFirestore());
  }

  // Delete timber type (soft delete by setting isActive = false)
  Future<void> deleteTimberType(String timberTypeId) async {
    await _firestore.collection('timber_types').doc(timberTypeId).update({
      'isActive': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Get price rules for a timber type
  Stream<List<PriceRuleModel>> getPriceRules(String timberTypeId) {
    return _firestore
        .collection('timber_types')
        .doc(timberTypeId)
        .collection('price_rules')
        .orderBy('priority', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => PriceRuleModel.fromFirestore(doc)).toList());
  }

  // Add price rule to timber type
  Future<String> addPriceRule(String timberTypeId, PriceRuleModel rule) async {
    final docRef = await _firestore
        .collection('timber_types')
        .doc(timberTypeId)
        .collection('price_rules')
        .add(rule.toFirestore());
    return docRef.id;
  }

  // Update price rule
  Future<void> updatePriceRule(String timberTypeId, PriceRuleModel rule) async {
    await _firestore
        .collection('timber_types')
        .doc(timberTypeId)
        .collection('price_rules')
        .doc(rule.ruleId)
        .update(rule.toFirestore());
  }

  // Delete price rule
  Future<void> deletePriceRule(String timberTypeId, String ruleId) async {
    await _firestore
        .collection('timber_types')
        .doc(timberTypeId)
        .collection('price_rules')
        .doc(ruleId)
        .delete();
  }

  // Get all pricing categories
  Future<List<PricingCategoryModel>> getPricingCategories() async {
    final snapshot = await _firestore.collection('pricing_categories').get();
    return snapshot.docs.map((doc) => PricingCategoryModel.fromFirestore(doc)).toList();
  }

  // Initialize default pricing categories (call once during app setup)
  Future<void> initializeDefaultCategories() async {
    final snapshot = await _firestore.collection('pricing_categories').get();

    if (snapshot.docs.isEmpty) {
      // Add default categories
      for (final category in PricingCategoryModel.defaultCategories) {
        await _firestore.collection('pricing_categories').doc(category.categoryId).set(category.toFirestore());
      }
    }
  }
}
