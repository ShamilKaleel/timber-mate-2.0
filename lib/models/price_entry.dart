import 'package:cloud_firestore/cloud_firestore.dart';

class PriceEntry {
  final String id;
  final String timberTypeName;
  final double pricePerUnit; // Price per cubic foot
  final List<String> assignedTreeIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PriceEntry({
    required this.id,
    required this.timberTypeName,
    required this.pricePerUnit,
    required this.assignedTreeIds,
    required this.createdAt,
    required this.updatedAt,
  });

  // Factory constructor to create PriceEntry from Firestore document
  factory PriceEntry.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PriceEntry(
      id: doc.id,
      timberTypeName: data['timberTypeName'] ?? '',
      pricePerUnit: (data['pricePerUnit'] ?? 0.0).toDouble(),
      assignedTreeIds: List<String>.from(data['assignedTreeIds'] ?? []),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  // Convert PriceEntry to Map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'timberTypeName': timberTypeName,
      'pricePerUnit': pricePerUnit,
      'assignedTreeIds': assignedTreeIds,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // CopyWith method for immutable updates
  PriceEntry copyWith({
    String? id,
    String? timberTypeName,
    double? pricePerUnit,
    List<String>? assignedTreeIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PriceEntry(
      id: id ?? this.id,
      timberTypeName: timberTypeName ?? this.timberTypeName,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      assignedTreeIds: assignedTreeIds ?? this.assignedTreeIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'PriceEntry(id: $id, timberType: $timberTypeName, '
        'price: \$${pricePerUnit.toStringAsFixed(2)}/ft³, '
        'trees: ${assignedTreeIds.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PriceEntry &&
        other.id == id &&
        other.timberTypeName == timberTypeName &&
        other.pricePerUnit == pricePerUnit &&
        other.assignedTreeIds.toString() == assignedTreeIds.toString() &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        timberTypeName.hashCode ^
        pricePerUnit.hashCode ^
        assignedTreeIds.hashCode ^
        createdAt.hashCode ^
        updatedAt.hashCode;
  }
}
