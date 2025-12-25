import 'package:cloud_firestore/cloud_firestore.dart';
import 'tree_service.dart';

class MigrationHelper {
  final TreeService _treeService = TreeService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _loadsCollection = 'loads';

  // Migrate all loads - backfill tree timestamps
  Future<Map<String, dynamic>> migrateAllTreeTimestamps(String userId) async {
    try {
      // Get all loads for the user
      final loadsSnapshot = await _firestore
          .collection(_loadsCollection)
          .where('userId', isEqualTo: userId)
          .get();

      int totalLoadsProcessed = 0;
      int totalTreesUpdated = 0;

      for (var loadDoc in loadsSnapshot.docs) {
        final loadData = loadDoc.data();
        final loadDate = (loadData['date'] as Timestamp).toDate();

        // Backfill timestamps for trees in this load
        final result = await _treeService.backfillTreeTimestamps(
          loadDoc.id,
          loadDate,
        );

        if (result['success'] == true) {
          totalLoadsProcessed++;
          totalTreesUpdated += result['updatedCount'] as int;
        }
      }

      return {
        'success': true,
        'message':
            'Migration completed: $totalLoadsProcessed loads, $totalTreesUpdated trees updated',
        'loadsProcessed': totalLoadsProcessed,
        'treesUpdated': totalTreesUpdated,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Migration failed: ${e.toString()}',
      };
    }
  }

  // Migrate a specific load's tree timestamps
  Future<Map<String, dynamic>> migrateLoadTreeTimestamps(
    String loadId,
    DateTime loadDate,
  ) async {
    try {
      final result = await _treeService.backfillTreeTimestamps(
        loadId,
        loadDate,
      );
      return result;
    } catch (e) {
      return {
        'success': false,
        'message': 'Failed to migrate load trees: ${e.toString()}',
      };
    }
  }
}
