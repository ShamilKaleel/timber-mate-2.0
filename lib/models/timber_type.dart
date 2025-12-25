import 'package:cloud_firestore/cloud_firestore.dart';

class TimberType {
  final String id;
  final String userId;
  final String name;
  final bool isActive;

  const TimberType({
    required this.id,
    required this.userId,
    required this.name,
    required this.isActive,
  });

  // Factory constructor to create TimberType from Firestore document
  factory TimberType.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TimberType(
      id: doc.id,
      userId: data['userId'] ?? '',
      name: data['name'] ?? '',
      isActive: data['isActive'] ?? true,
    );
  }

  // Convert TimberType to Map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'name': name,
      'isActive': isActive,
    };
  }

  // CopyWith method for immutable updates
  TimberType copyWith({
    String? id,
    String? userId,
    String? name,
    bool? isActive,
  }) {
    return TimberType(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'TimberType(id: $id, userId: $userId, name: $name, isActive: $isActive)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimberType &&
        other.id == id &&
        other.userId == userId &&
        other.name == name &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    return id.hashCode ^ userId.hashCode ^ name.hashCode ^ isActive.hashCode;
  }
}
