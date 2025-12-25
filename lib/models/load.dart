import 'package:cloud_firestore/cloud_firestore.dart';

class Load {
  final String id;
  final String userId;
  final String title;
  final DateTime date;
  final String status; // 'draft' or 'completed'
  final String? note;
  final Map<String, String> totals; // Map<timberTypeName, "X cubic feet Y inches">

  const Load({
    required this.id,
    required this.userId,
    required this.title,
    required this.date,
    required this.status,
    this.note,
    required this.totals,
  });

  // Factory constructor to create Load from Firestore document
  factory Load.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Load(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? '',
      date: (data['date'] as Timestamp).toDate(),
      status: data['status'] ?? 'draft',
      note: data['note'],
      totals: Map<String, String>.from(data['totals'] ?? {}),
    );
  }

  // Convert Load to Map for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'title': title,
      'date': Timestamp.fromDate(date),
      'status': status,
      'note': note,
      'totals': totals,
    };
  }

  // CopyWith method for immutable updates
  Load copyWith({
    String? id,
    String? userId,
    String? title,
    DateTime? date,
    String? status,
    String? note,
    Map<String, String>? totals,
  }) {
    return Load(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      date: date ?? this.date,
      status: status ?? this.status,
      note: note ?? this.note,
      totals: totals ?? this.totals,
    );
  }

  @override
  String toString() {
    return 'Load(id: $id, userId: $userId, title: $title, date: $date, status: $status, note: $note, totals: $totals)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Load &&
        other.id == id &&
        other.userId == userId &&
        other.title == title &&
        other.date == date &&
        other.status == status &&
        other.note == note &&
        other.totals.toString() == totals.toString();
  }

  @override
  int get hashCode {
    return id.hashCode ^
        userId.hashCode ^
        title.hashCode ^
        date.hashCode ^
        status.hashCode ^
        note.hashCode ^
        totals.hashCode;
  }
}
