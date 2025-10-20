import 'package:cloud_firestore/cloud_firestore.dart';

enum LoadStatus {
  draft, // Load is being created/edited
  completed, // Load is finalized
  invoiced, // Invoice has been generated
}

class LoadModel {
  final String loadId;
  final String userId; // Owner of this load
  final String loadNumber; // User-facing ID (e.g., "LOAD-2025-001")
  final DateTime loadDate; // Date of the load
  final String location; // Optional location information
  final LoadStatus status;
  final String notes; // Optional notes about the load

  // Calculated totals (sum of all trees)
  final double totalVolumeCubicFeet;
  final double totalVolumeInches;
  final double totalPrice;

  final DateTime createdAt;
  final DateTime updatedAt;

  const LoadModel({
    required this.loadId,
    required this.userId,
    required this.loadNumber,
    required this.loadDate,
    this.location = '',
    this.status = LoadStatus.draft,
    this.notes = '',
    this.totalVolumeCubicFeet = 0,
    this.totalVolumeInches = 0,
    this.totalPrice = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  // Convert from Firestore document
  factory LoadModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LoadModel(
      loadId: doc.id,
      userId: data['userId'] ?? '',
      loadNumber: data['loadNumber'] ?? '',
      loadDate: (data['loadDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      location: data['location'] ?? '',
      status: _statusFromString(data['status'] ?? 'draft'),
      notes: data['notes'] ?? '',
      totalVolumeCubicFeet: (data['totalVolumeCubicFeet'] ?? 0).toDouble(),
      totalVolumeInches: (data['totalVolumeInches'] ?? 0).toDouble(),
      totalPrice: (data['totalPrice'] ?? 0).toDouble(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  // Convert to Firestore map
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'loadNumber': loadNumber,
      'loadDate': Timestamp.fromDate(loadDate),
      'location': location,
      'status': _statusToString(status),
      'notes': notes,
      'totalVolumeCubicFeet': totalVolumeCubicFeet,
      'totalVolumeInches': totalVolumeInches,
      'totalPrice': totalPrice,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Create a copy with updated fields
  LoadModel copyWith({
    String? loadId,
    String? userId,
    String? loadNumber,
    DateTime? loadDate,
    String? location,
    LoadStatus? status,
    String? notes,
    double? totalVolumeCubicFeet,
    double? totalVolumeInches,
    double? totalPrice,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LoadModel(
      loadId: loadId ?? this.loadId,
      userId: userId ?? this.userId,
      loadNumber: loadNumber ?? this.loadNumber,
      loadDate: loadDate ?? this.loadDate,
      location: location ?? this.location,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      totalVolumeCubicFeet: totalVolumeCubicFeet ?? this.totalVolumeCubicFeet,
      totalVolumeInches: totalVolumeInches ?? this.totalVolumeInches,
      totalPrice: totalPrice ?? this.totalPrice,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Helper methods for LoadStatus enum conversion
  static LoadStatus _statusFromString(String status) {
    switch (status) {
      case 'draft':
        return LoadStatus.draft;
      case 'completed':
        return LoadStatus.completed;
      case 'invoiced':
        return LoadStatus.invoiced;
      default:
        return LoadStatus.draft;
    }
  }

  static String _statusToString(LoadStatus status) {
    switch (status) {
      case LoadStatus.draft:
        return 'draft';
      case LoadStatus.completed:
        return 'completed';
      case LoadStatus.invoiced:
        return 'invoiced';
    }
  }

  // Get human-readable status
  String get statusDisplay {
    switch (status) {
      case LoadStatus.draft:
        return 'Draft';
      case LoadStatus.completed:
        return 'Completed';
      case LoadStatus.invoiced:
        return 'Invoiced';
    }
  }

  // Get formatted volume display
  String get volumeDisplay =>
      '${totalVolumeCubicFeet.toStringAsFixed(0)} ft³ ${totalVolumeInches.toStringAsFixed(0)} in';

  // Get formatted price display
  String get priceDisplay => '\$${totalPrice.toStringAsFixed(2)}';

  // Check if load can be edited
  bool get canEdit => status == LoadStatus.draft;

  // Check if load can be marked as completed
  bool get canComplete => status == LoadStatus.draft;

  // Check if load can be invoiced
  bool get canInvoice => status == LoadStatus.completed;

  // Create an empty load for a user
  factory LoadModel.empty(String userId) {
    final now = DateTime.now();
    return LoadModel(
      loadId: '',
      userId: userId,
      loadNumber: '', // Will be generated
      loadDate: now,
      createdAt: now,
      updatedAt: now,
    );
  }
}
