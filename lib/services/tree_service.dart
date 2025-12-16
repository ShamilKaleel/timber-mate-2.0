import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/tree.dart';
import '../services/hoppus_service.dart';

class TreeService {
  static final TreeService _instance = TreeService._internal();
  factory TreeService() => _instance;
  TreeService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _loadsCollection = 'loads';
  final String _treesSubcollection = 'trees';

  // Get stream of trees for a specific load
  Stream<List<Tree>> getTrees(String loadId) {
    try {
      return _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .orderBy('createdAt', descending: false)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map((doc) => Tree.fromFirestore(doc)).toList();
      });
    } catch (e) {
      throw Exception('Failed to fetch trees: ${e.toString()}');
    }
  }

  // Add a tree to a load
  Future<Map<String, dynamic>> addTree({
    required String loadId,
    required String timberTypeName,
    required int length,
    required int circumference,
  }) async {
    try {
      // Validate inputs
      if (timberTypeName.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Please select a timber type',
        };
      }

      if (length <= 0) {
        return {
          'success': false,
          'message': 'Length must be greater than 0',
        };
      }

      if (circumference <= 0) {
        return {
          'success': false,
          'message': 'Circumference must be greater than 0',
        };
      }

      // Calculate volume using HoppusService
      final calculation = HoppusService.calculate(
        length.toDouble(),
        circumference.toDouble(),
      );

      if (!calculation.isValid) {
        return {
          'success': false,
          'message': calculation.errorMessage ?? 'Invalid calculation',
        };
      }

      // Add the tree to the subcollection
      final docRef = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .add({
        'timberTypeName': timberTypeName.trim(),
        'length': length,
        'circumference': circumference,
        'cubicFeet': calculation.cubicFeet,
        'inches': calculation.inches,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return {
        'success': true,
        'message': 'Tree added successfully',
        'id': docRef.id,
        'cubicFeet': calculation.cubicFeet,
        'inches': calculation.inches,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to add tree: ${e.toString()}',
      };
    }
  }

  // Delete a tree from a load
  Future<Map<String, dynamic>> deleteTree({
    required String loadId,
    required String treeId,
  }) async {
    try {
      // Get tree document to check if it's priced
      final treeDoc = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .doc(treeId)
          .get();

      if (!treeDoc.exists) {
        return {
          'success': false,
          'message': 'Tree not found',
        };
      }

      final treeData = treeDoc.data() as Map<String, dynamic>;
      final priceEntryId = treeData['priceEntryId'];

      // Delete the tree
      await treeDoc.reference.delete();

      // If tree was priced, remove it from the price entry's assignedTreeIds
      if (priceEntryId != null) {
        await _firestore
            .collection(_loadsCollection)
            .doc(loadId)
            .collection('price_entries')
            .doc(priceEntryId)
            .update({
          'assignedTreeIds': FieldValue.arrayRemove([treeId]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      return {
        'success': true,
        'message': 'Tree deleted successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to delete tree: ${e.toString()}',
      };
    }
  }

  // Get count of trees in a load
  Future<int> getTreeCount(String loadId) async {
    try {
      final snapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .get();

      return snapshot.docs.length;
    } catch (e) {
      return 0;
    }
  }

  // Backfill timestamps for existing trees based on load date
  Future<Map<String, dynamic>> backfillTreeTimestamps(
    String loadId,
    DateTime loadDate,
  ) async {
    try {
      final treesSnapshot = await _firestore
          .collection(_loadsCollection)
          .doc(loadId)
          .collection(_treesSubcollection)
          .get();

      int index = 0;
      int updatedCount = 0;

      for (var doc in treesSnapshot.docs) {
        // Check if tree already has timestamp
        if (doc.data()['createdAt'] == null) {
          // Assign timestamp based on load date + index minutes
          // This maintains current order while adding unique timestamps
          final treeTimestamp = loadDate.add(Duration(minutes: index));

          await doc.reference.update({
            'createdAt': Timestamp.fromDate(treeTimestamp),
          });

          updatedCount++;
        }
        index++;
      }

      return {
        'success': true,
        'message': 'Updated $updatedCount trees with timestamps',
        'updatedCount': updatedCount,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to backfill timestamps: ${e.toString()}',
      };
    }
  }
}
