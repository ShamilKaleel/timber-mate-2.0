import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/load_model.dart';
import '../models/tree_model.dart';
import '../models/price_override_model.dart';
import '../services/pricing_service.dart';

class LoadService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final PricingService _pricingService = PricingService();

  // Get all loads for a user
  Stream<List<LoadModel>> getUserLoads(String userId) {
    return _firestore
        .collection('loads')
        .where('userId', isEqualTo: userId)
        .orderBy('loadDate', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => LoadModel.fromFirestore(doc)).toList());
  }

  // Get single load
  Future<LoadModel?> getLoad(String loadId) async {
    final doc = await _firestore.collection('loads').doc(loadId).get();
    if (!doc.exists) return null;
    return LoadModel.fromFirestore(doc);
  }

  // Create new load
  Future<String> createLoad(LoadModel load) async {
    // Generate load number if not provided
    String loadNumber = load.loadNumber;
    if (loadNumber.isEmpty) {
      loadNumber = await _generateLoadNumber(load.userId);
    }

    final loadWithNumber = load.copyWith(loadNumber: loadNumber);
    final docRef =
        await _firestore.collection('loads').add(loadWithNumber.toFirestore());
    return docRef.id;
  }

  // Update load
  Future<void> updateLoad(LoadModel load) async {
    await _firestore
        .collection('loads')
        .doc(load.loadId)
        .update(load.copyWith(updatedAt: DateTime.now()).toFirestore());
  }

  // Delete load
  Future<void> deleteLoad(String loadId) async {
    // Delete all trees in the load
    final treesSnapshot = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .get();

    for (final treeDoc in treesSnapshot.docs) {
      await treeDoc.reference.delete();
    }

    // Delete all price overrides
    final overridesSnapshot = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('price_overrides')
        .get();

    for (final overrideDoc in overridesSnapshot.docs) {
      await overrideDoc.reference.delete();
    }

    // Delete the load
    await _firestore.collection('loads').doc(loadId).delete();
  }

  // Get trees for a load
  Stream<List<TreeModel>> getLoadTrees(String loadId) {
    return _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .orderBy('treeNumber')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => TreeModel.fromFirestore(doc)).toList());
  }

  // Add tree to load
  Future<String> addTree(String loadId, TreeModel tree) async {
    final docRef = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .add(tree.toFirestore());

    // Recalculate load totals
    await _recalculateLoadTotals(loadId);

    return docRef.id;
  }

  // Update tree
  Future<void> updateTree(String loadId, TreeModel tree) async {
    await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .doc(tree.treeId)
        .update(tree.copyWith(updatedAt: DateTime.now()).toFirestore());

    // Recalculate load totals
    await _recalculateLoadTotals(loadId);
  }

  // Delete tree
  Future<void> deleteTree(String loadId, String treeId) async {
    await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .doc(treeId)
        .delete();

    // Recalculate load totals
    await _recalculateLoadTotals(loadId);
  }

  // Get price overrides for a load
  Future<List<PriceOverrideModel>> getLoadPriceOverrides(String loadId) async {
    final snapshot = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('price_overrides')
        .get();

    return snapshot.docs
        .map((doc) => PriceOverrideModel.fromFirestore(doc))
        .toList();
  }

  // Add or update price override
  Future<String> setPriceOverride(
      String loadId, PriceOverrideModel override) async {
    // Check if override for this timber type already exists
    final existing = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('price_overrides')
        .where('timberTypeId', isEqualTo: override.timberTypeId)
        .get();

    String overrideId;

    if (existing.docs.isNotEmpty) {
      // Update existing override
      overrideId = existing.docs.first.id;
      await _firestore
          .collection('loads')
          .doc(loadId)
          .collection('price_overrides')
          .doc(overrideId)
          .update(override.toFirestore());
    } else {
      // Create new override
      final docRef = await _firestore
          .collection('loads')
          .doc(loadId)
          .collection('price_overrides')
          .add(override.toFirestore());
      overrideId = docRef.id;
    }

    // Recalculate affected trees
    await _recalculateTreesForTimberType(loadId, override.timberTypeId);

    return overrideId;
  }

  // Delete price override
  Future<void> deletePriceOverride(
      String loadId, String overrideId, String timberTypeId) async {
    await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('price_overrides')
        .doc(overrideId)
        .delete();

    // Recalculate affected trees
    await _recalculateTreesForTimberType(loadId, timberTypeId);
  }

  // Mark load as completed
  Future<void> completeLoad(String loadId) async {
    await _firestore.collection('loads').doc(loadId).update({
      'status': 'completed',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Mark load as invoiced
  Future<void> invoiceLoad(String loadId) async {
    await _firestore.collection('loads').doc(loadId).update({
      'status': 'invoiced',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Private helper: Generate load number
  Future<String> _generateLoadNumber(String userId) async {
    final year = DateTime.now().year;
    final prefix = 'LOAD-$year-';

    // Get count of loads for this user this year
    final snapshot = await _firestore
        .collection('loads')
        .where('userId', isEqualTo: userId)
        .where('loadNumber', isGreaterThanOrEqualTo: prefix)
        .where('loadNumber', isLessThan: '${prefix}ZZZ')
        .get();

    final count = snapshot.docs.length + 1;
    return '$prefix${count.toString().padLeft(3, '0')}';
  }

  // Private helper: Recalculate load totals
  Future<void> _recalculateLoadTotals(String loadId) async {
    final treesSnapshot = await _firestore
        .collection('loads')
        .doc(loadId)
        .collection('trees')
        .get();

    final trees =
        treesSnapshot.docs.map((doc) => TreeModel.fromFirestore(doc)).toList();

    final totals = _pricingService.calculateLoadTotals(trees);

    await _firestore.collection('loads').doc(loadId).update({
      'totalVolumeCubicFeet': totals['totalVolumeCubicFeet'],
      'totalVolumeInches': totals['totalVolumeInches'],
      'totalPrice': totals['totalPrice'],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Private helper: Recalculate trees when price override changes
  Future<void> _recalculateTreesForTimberType(
      String loadId, String timberTypeId) async {
    // This is a placeholder - in a full implementation, you would:
    // 1. Get all trees of this timber type
    // 2. Recalculate their prices
    // 3. Update them
    // 4. Recalculate load totals
    // For now, just recalculate totals
    await _recalculateLoadTotals(loadId);
  }
}
