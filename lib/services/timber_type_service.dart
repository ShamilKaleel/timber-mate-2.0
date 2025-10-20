import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/timber_type.dart';

class TimberTypeService {
  static final TimberTypeService _instance = TimberTypeService._internal();
  factory TimberTypeService() => _instance;
  TimberTypeService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collectionName = 'timber_types';

  // Get stream of timber types for a specific user
  Stream<List<TimberType>> getTimberTypes(String userId) {
    try {
      return _firestore
          .collection(_collectionName)
          .where('userId', isEqualTo: userId)
          .snapshots()
          .map((snapshot) {
        final timberTypes = snapshot.docs.map((doc) => TimberType.fromFirestore(doc)).toList();
        // Sort alphabetically by name in Flutter (no Firestore index needed)
        timberTypes.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return timberTypes;
      });
    } catch (e) {
      throw Exception('Failed to fetch timber types: ${e.toString()}');
    }
  }

  // Create a new timber type
  Future<Map<String, dynamic>> createTimberType({
    required String userId,
    required String name,
    bool isActive = true,
  }) async {
    try {
      // Validate name
      if (name.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Timber type name cannot be empty',
        };
      }

      // Check if timber type with same name already exists for this user
      final existingQuery = await _firestore
          .collection(_collectionName)
          .where('userId', isEqualTo: userId)
          .where('name', isEqualTo: name.trim())
          .get();

      if (existingQuery.docs.isNotEmpty) {
        return {
          'success': false,
          'message': 'A timber type with this name already exists',
        };
      }

      // Create the timber type
      final docRef = await _firestore.collection(_collectionName).add({
        'userId': userId,
        'name': name.trim(),
        'isActive': isActive,
      });

      return {
        'success': true,
        'message': 'Timber type created successfully',
        'id': docRef.id,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to create timber type: ${e.toString()}',
      };
    }
  }

  // Update an existing timber type
  Future<Map<String, dynamic>> updateTimberType({
    required String id,
    required String name,
    required bool isActive,
    required String userId,
  }) async {
    try {
      // Validate name
      if (name.trim().isEmpty) {
        return {
          'success': false,
          'message': 'Timber type name cannot be empty',
        };
      }

      // Check if timber type with same name already exists for this user (excluding current)
      final existingQuery = await _firestore
          .collection(_collectionName)
          .where('userId', isEqualTo: userId)
          .where('name', isEqualTo: name.trim())
          .get();

      final duplicateExists = existingQuery.docs.any((doc) => doc.id != id);
      if (duplicateExists) {
        return {
          'success': false,
          'message': 'A timber type with this name already exists',
        };
      }

      // Update the timber type
      await _firestore.collection(_collectionName).doc(id).update({
        'name': name.trim(),
        'isActive': isActive,
      });

      return {
        'success': true,
        'message': 'Timber type updated successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to update timber type: ${e.toString()}',
      };
    }
  }

  // Toggle active status of a timber type
  Future<Map<String, dynamic>> toggleActiveStatus({
    required String id,
    required bool currentStatus,
  }) async {
    try {
      await _firestore.collection(_collectionName).doc(id).update({
        'isActive': !currentStatus,
      });

      return {
        'success': true,
        'message': 'Status updated successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to update status: ${e.toString()}',
      };
    }
  }

  // Get a single timber type by ID
  Future<TimberType?> getTimberTypeById(String id) async {
    try {
      final doc = await _firestore.collection(_collectionName).doc(id).get();
      if (doc.exists) {
        return TimberType.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch timber type: ${e.toString()}');
    }
  }
}
