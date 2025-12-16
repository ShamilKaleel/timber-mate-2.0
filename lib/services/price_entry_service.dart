import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/price_entry.dart';
import '../models/tree.dart';

class PriceEntryService {
  static final PriceEntryService _instance = PriceEntryService._internal();
  factory PriceEntryService() => _instance;
  PriceEntryService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _loadsCollection = 'loads';
  final String _treesSubcollection = 'trees';
  final String _priceEntriesSubcollection = 'price_entries';

  // Get stream of price entries for a specific load
  Stream<List<PriceEntry>> getPriceEntries(String loadId) {
    try {
      return _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .orderBy('createdAt', descending: false)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs
            .map((doc) => PriceEntry.fromFirestore(doc))
            .toList();
      });
    } catch (e) {
      throw Exception('Failed to fetch price entries: ${e.toString()}');
    }
  }

  // Create a new price entry
  Future<Map<String, dynamic>> createPriceEntry({
    required String loadId,
    required String timberTypeName,
    required double pricePerUnit,
    required List<String> treeIds,
  }) async {
    try {
      // Validate inputs
      if (timberTypeName.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Please select a timber type',
        };
      }

      if (pricePerUnit <= 0) {
        return {
          'success': false,
          'message': 'Price must be greater than 0',
        };
      }

      if (treeIds.isEmpty) {
        return {
          'success': false,
          'message': 'Please select at least one tree',
        };
      }

      // Check if timber type already has a price entry
      final existingEntries = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .where('timberTypeName', isEqualTo: timberTypeName.trim())
          .get();

      if (existingEntries.docs.isNotEmpty) {
        return {
          'success': false,
          'message': 'This timber type already has a price entry',
        };
      }

      // Check if any trees are already priced
      final treesSnapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .where(FieldPath.documentId, whereIn: treeIds)
          .get();

      final alreadyPricedTrees = treesSnapshot.docs.where((doc) {
        final data = doc.data();
        return data['priceEntryId'] != null;
      }).toList();

      if (alreadyPricedTrees.isNotEmpty) {
        return {
          'success': false,
          'message': 'Some trees are already assigned to a price entry',
        };
      }

      // Create price entry
      final now = DateTime.now();
      final docRef = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .add({
        'timberTypeName': timberTypeName.trim(),
        'pricePerUnit': pricePerUnit,
        'assignedTreeIds': treeIds,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': Timestamp.fromDate(now),
      });

      // Update tree documents with priceEntryId (batch update)
      final batch = _firestore.batch();
      for (var treeId in treeIds) {
        final treeRef = _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection(_treesSubcollection)
            .doc(treeId);
        batch.update(treeRef, {'priceEntryId': docRef.id});
      }
      await batch.commit();

      return {
        'success': true,
        'message': 'Price entry created successfully',
        'id': docRef.id,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to create price entry: ${e.toString()}',
      };
    }
  }

  // Update an existing price entry
  Future<Map<String, dynamic>> updatePriceEntry({
    required String loadId,
    required String priceEntryId,
    required double pricePerUnit,
    required List<String> treeIds,
  }) async {
    try {
      // Validate inputs
      if (pricePerUnit <= 0) {
        return {
          'success': false,
          'message': 'Price must be greater than 0',
        };
      }

      if (treeIds.isEmpty) {
        return {
          'success': false,
          'message': 'Please select at least one tree',
        };
      }

      // Get current price entry
      final priceEntryDoc = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId)
          .get();

      if (!priceEntryDoc.exists) {
        return {
          'success': false,
          'message': 'Price entry not found',
        };
      }

      final currentEntry = PriceEntry.fromFirestore(priceEntryDoc);
      final previousTreeIds = currentEntry.assignedTreeIds;

      // Identify trees to remove and add
      final treesToRemove =
          previousTreeIds.where((id) => !treeIds.contains(id)).toList();
      final treesToAdd =
          treeIds.where((id) => !previousTreeIds.contains(id)).toList();

      // Check if newly added trees are already priced (elsewhere)
      if (treesToAdd.isNotEmpty) {
        final newTreesSnapshot = await _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection(_treesSubcollection)
            .where(FieldPath.documentId, whereIn: treesToAdd)
            .get();

        final alreadyPriced = newTreesSnapshot.docs.where((doc) {
          final data = doc.data();
          final existingPriceId = data['priceEntryId'];
          // It's OK if it's already assigned to THIS price entry
          return existingPriceId != null && existingPriceId != priceEntryId;
        }).toList();

        if (alreadyPriced.isNotEmpty) {
          return {
            'success': false,
            'message': 'Some trees are already assigned to another price entry',
          };
        }
      }

      // Update price entry document
      await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId)
          .update({
        'pricePerUnit': pricePerUnit,
        'assignedTreeIds': treeIds,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      // Batch update tree priceEntryId fields
      final batch = _firestore.batch();

      // Clear priceEntryId from removed trees
      for (var treeId in treesToRemove) {
        final treeRef = _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection(_treesSubcollection)
            .doc(treeId);
        batch.update(treeRef, {'priceEntryId': null});
      }

      // Set priceEntryId on newly added trees
      for (var treeId in treesToAdd) {
        final treeRef = _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection(_treesSubcollection)
            .doc(treeId);
        batch.update(treeRef, {'priceEntryId': priceEntryId});
      }

      await batch.commit();

      return {
        'success': true,
        'message': 'Price entry updated successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to update price entry: ${e.toString()}',
      };
    }
  }

  // Delete a price entry
  Future<Map<String, dynamic>> deletePriceEntry({
    required String loadId,
    required String priceEntryId,
  }) async {
    try {
      // Get price entry to find assigned trees
      final priceEntryDoc = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId)
          .get();

      if (!priceEntryDoc.exists) {
        return {
          'success': false,
          'message': 'Price entry not found',
        };
      }

      final priceEntry = PriceEntry.fromFirestore(priceEntryDoc);

      // Clear priceEntryId from all assigned trees
      final batch = _firestore.batch();
      for (var treeId in priceEntry.assignedTreeIds) {
        final treeRef = _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection(_treesSubcollection)
            .doc(treeId);
        batch.update(treeRef, {'priceEntryId': null});
      }
      await batch.commit();

      // Delete price entry document
      await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId)
          .delete();

      return {
        'success': true,
        'message': 'Price entry deleted successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to delete price entry: ${e.toString()}',
      };
    }
  }

  // Remove a single tree from a price entry
  Future<Map<String, dynamic>> removeTreeFromPriceEntry({
    required String loadId,
    required String priceEntryId,
    required String treeId,
  }) async {
    try {
      // Verify price entry exists
      final priceEntryDoc = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId)
          .get();

      if (!priceEntryDoc.exists) {
        return {
          'success': false,
          'message': 'Price entry not found',
        };
      }

      // Batch update: remove from array and clear tree's priceEntryId
      final batch = _firestore.batch();

      // Remove tree ID from assignedTreeIds array
      final priceEntryRef = _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .doc(priceEntryId);
      batch.update(priceEntryRef, {
        'assignedTreeIds': FieldValue.arrayRemove([treeId]),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      // Clear priceEntryId from tree
      final treeRef = _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .doc(treeId);
      batch.update(treeRef, {'priceEntryId': null});

      await batch.commit();

      return {
        'success': true,
        'message': 'Tree removed from price entry',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to remove tree: ${e.toString()}',
      };
    }
  }

  // Get unpriced trees by timber type
  Future<List<Tree>> getUnpricedTreesByType({
    required String loadId,
    required String timberTypeName,
  }) async {
    try {
      final treesSnapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .where('timberTypeName', isEqualTo: timberTypeName)
          .get();

      // Filter trees where priceEntryId is null (unpriced)
      final unpricedTrees = treesSnapshot.docs
          .where((doc) {
            final data = doc.data();
            return data['priceEntryId'] == null;
          })
          .map((doc) => Tree.fromFirestore(doc))
          .toList();

      return unpricedTrees;
    } catch (e) {
      throw Exception('Failed to fetch unpriced trees: ${e.toString()}');
    }
  }

  // Get timber types that don't have price entries yet
  Future<List<String>> getAvailableTimberTypes(String loadId) async {
    try {
      // Get all trees in the load
      final treesSnapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .get();

      // Get unique timber type names from all trees
      final allTimberTypes = treesSnapshot.docs
          .map((doc) => doc.data()['timberTypeName'] as String)
          .toSet()
          .toList();

      // Get all price entries for this load
      final priceEntriesSnapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_priceEntriesSubcollection)
          .get();

      // Get timber types that already have price entries
      final pricedTimberTypes = priceEntriesSnapshot.docs
          .map((doc) => doc.data()['timberTypeName'] as String)
          .toSet();

      // Return timber types that don't have price entries
      return allTimberTypes
          .where((type) => !pricedTimberTypes.contains(type))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch available timber types: ${e.toString()}');
    }
  }
}
