import 'package:cloud_firestore/cloud_firestore.dart';

class Tree {
  final String id;
  final String timberTypeName; // Just the name, no ID relationship
  final int length; // in feet (integer)
  final int circumference; // in inches (integer)
  final int cubicFeet; // volume result (integer)
  final int inches; // volume result (integer)
  final DateTime? createdAt; // timestamp for chronological sorting
  final String? priceEntryId; // Reference to price entry (null = unpriced)

  const Tree({
    required this.id,
    required this.timberTypeName,
    required this.length,
    required this.circumference,
    required this.cubicFeet,
    required this.inches,
    this.createdAt,
    this.priceEntryId,
  });

  // Factory constructor to create Tree from Firestore document
  factory Tree.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Tree(
      id: doc.id,
      timberTypeName: data['timberTypeName'] ?? '',
      length: data['length'] ?? 0,
      circumference: data['circumference'] ?? 0,
      cubicFeet: data['cubicFeet'] ?? 0,
      inches: data['inches'] ?? 0,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
      priceEntryId: data['priceEntryId'],
    );
  }

  // Convert Tree to Map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'timberTypeName': timberTypeName,
      'length': length,
      'circumference': circumference,
      'cubicFeet': cubicFeet,
      'inches': inches,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      'priceEntryId': priceEntryId,
    };
  }

  // Get volume as formatted string
  String get volumeString => '$cubicFeet ft³ $inches in';

  // CopyWith method for immutable updates
  Tree copyWith({
    String? id,
    String? timberTypeName,
    int? length,
    int? circumference,
    int? cubicFeet,
    int? inches,
    DateTime? createdAt,
    String? priceEntryId,
  }) {
    return Tree(
      id: id ?? this.id,
      timberTypeName: timberTypeName ?? this.timberTypeName,
      length: length ?? this.length,
      circumference: circumference ?? this.circumference,
      cubicFeet: cubicFeet ?? this.cubicFeet,
      inches: inches ?? this.inches,
      createdAt: createdAt ?? this.createdAt,
      priceEntryId: priceEntryId ?? this.priceEntryId,
    );
  }

  @override
  String toString() {
    return 'Tree(id: $id, timberTypeName: $timberTypeName, '
        'length: $length ft, circumference: $circumference in, volume: $volumeString)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Tree &&
        other.id == id &&
        other.timberTypeName == timberTypeName &&
        other.length == length &&
        other.circumference == circumference &&
        other.cubicFeet == cubicFeet &&
        other.inches == inches &&
        other.createdAt == createdAt &&
        other.priceEntryId == priceEntryId;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        timberTypeName.hashCode ^
        length.hashCode ^
        circumference.hashCode ^
        cubicFeet.hashCode ^
        inches.hashCode ^
        createdAt.hashCode ^
        priceEntryId.hashCode;
  }
}
