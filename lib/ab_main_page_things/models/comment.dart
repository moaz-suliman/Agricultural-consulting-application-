import 'package:cloud_firestore/cloud_firestore.dart';

class Comment {
  String id;
  String username;
  String content;
  bool isLiked;
  String userId;
  DateTime? createdAt;
  int likeCount;  // New field for like count
  List<String> likedBy;  // New field to track who liked the comment
  
  Comment({
    required this.username, 
    required this.content, 
    this.isLiked = false,
    this.id = '',
    this.userId = '',
    this.createdAt,
    this.likeCount = 0,
    this.likedBy = const [],
  });
  
  factory Comment.fromFirestore(Map<String, dynamic> data, String id) {
    return Comment(
      id: id,
      username: data['username'] ?? '',
      content: data['content'] ?? '',
      isLiked: false, // Will be set by checking if current user is in likedBy
      userId: data['userId'] ?? '',
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : null,
      likeCount: data['likeCount'] ?? 0,
      likedBy: List<String>.from(data['likedBy'] ?? []),
    );
  }
  
  Map<String, dynamic> toFirestore() {
    return {
      'username': username,
      'content': content,
      'isLiked': isLiked,
      'userId': userId,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'likeCount': likeCount,
      'likedBy': likedBy,
    };
  }
}