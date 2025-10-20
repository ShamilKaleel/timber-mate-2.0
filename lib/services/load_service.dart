import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/load.dart';
import '../models/tree.dart';

class LoadService {
  static final LoadService _instance = LoadService._internal();
  factory LoadService() => _instance;
  LoadService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collectionName = 'loads';

  // Get stream of loads for a specific user
  Stream<List<Load>> getLoads(String userId) {
    try {
      return _firestore
          .collection(_collectionName)
          .where('userId', isEqualTo: userId)
          .snapshots()
          .map((snapshot) {
        final loads = snapshot.docs.map((doc) => Load.fromFirestore(doc)).toList();
        // Sort by date (newest first)
        loads.sort((a, b) => b.date.compareTo(a.date));
        return loads;
      });
    } catch (e) {
      throw Exception('Failed to fetch loads: ${e.toString()}');
    }
  }

  // Create a new load
  Future<Map<String, dynamic>> createLoad({
    required String userId,
    required String title,
    String? note,
  }) async {
    try {
      // Validate title
      if (title.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Load title cannot be empty',
        };
      }

      // Create the load with empty totals (will be updated when trees are added)
      final docRef = await _firestore.collection(_collectionName).add({
        'userId': userId,
        'title': title.trim(),
        'date': Timestamp.fromDate(DateTime.now()),
        'status': 'draft',
        'note': note?.trim(),
        'totals': {},
      });

      return {
        'success': true,
        'message': 'Load created successfully',
        'id': docRef.id,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to create load: ${e.toString()}',
      };
    }
  }

  // Update an existing load
  Future<Map<String, dynamic>> updateLoad({
    required String id,
    required String title,
    String? note,
    String? status,
  }) async {
    try {
      // Validate title
      if (title.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Load title cannot be empty',
        };
      }

      final updateData = <String, dynamic>{
        'title': title.trim(),
        'note': note?.trim(),
      };

      if (status != null) {
        updateData['status'] = status;
      }

      await _firestore.collection(_collectionName).doc(id).update(updateData);

      return {
        'success': true,
        'message': 'Load updated successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to update load: ${e.toString()}',
      };
    }
  }

  // Calculate and update totals for a load based on its trees
  Future<Map<String, dynamic>> updateLoadTotals(String loadId) async {
    try {
      // Get all trees for this load
      final treesSnapshot = await _firestore
          .collection(_collectionName)
          .doc(loadId)
          .collection('trees')
          .get();

      // Calculate totals grouped by timber type
      final Map<String, Map<String, int>> totalsMap = {};

      for (var doc in treesSnapshot.docs) {
        final tree = Tree.fromFirestore(doc);
        final typeName = tree.timberTypeName;

        if (!totalsMap.containsKey(typeName)) {
          totalsMap[typeName] = {'cubicFeet': 0, 'inches': 0};
        }

        // Add this tree's volume to the total
        totalsMap[typeName]!['cubicFeet'] =
            totalsMap[typeName]!['cubicFeet']! + tree.cubicFeet;
        totalsMap[typeName]!['inches'] =
            totalsMap[typeName]!['inches']! + tree.inches;

        // Handle inch overflow (12 inches = 1 cubic foot)
        if (totalsMap[typeName]!['inches']! >= 12) {
          final extraFeet = totalsMap[typeName]!['inches']! ~/ 12;
          totalsMap[typeName]!['cubicFeet'] =
              totalsMap[typeName]!['cubicFeet']! + extraFeet;
          totalsMap[typeName]!['inches'] =
              totalsMap[typeName]!['inches']! % 12;
        }
      }

      // Convert to formatted strings
      final Map<String, String> totals = {};
      totalsMap.forEach((typeName, values) {
        totals[typeName] =
            '${values['cubicFeet']} cubic feet ${values['inches']} inches';
      });

      // Update the load document with new totals
      await _firestore.collection(_collectionName).doc(loadId).update({
        'totals': totals,
      });

      return {
        'success': true,
        'message': 'Totals updated successfully',
        'totals': totals,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to update totals: ${e.toString()}',
      };
    }
  }

  // Get a single load by ID
  Future<Load?> getLoadById(String id) async {
    try {
      final doc = await _firestore.collection(_collectionName).doc(id).get();
      if (doc.exists) {
        return Load.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch load: ${e.toString()}');
    }
  }

  // Delete a load (and all its trees)
  Future<Map<String, dynamic>> deleteLoad(String id) async {
    try {
      // Delete all trees in the subcollection first
      final treesSnapshot = await _firestore
          .collection(_collectionName)
          .doc(id)
          .collection('trees')
          .get();

      for (var doc in treesSnapshot.docs) {
        await doc.reference.delete();
      }

      // Then delete the load document
      await _firestore.collection(_collectionName).doc(id).delete();

      return {
        'success': true,
        'message': 'Load deleted successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to delete load: ${e.toString()}',
      };
    }
  }
}
