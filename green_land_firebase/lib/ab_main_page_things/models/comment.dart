import 'package:cloud_firestore/cloud_firestore.dart';

class Comment {
  String id;
  String username;
  String content;
  bool isLiked;
  String userId;
  String? userProfileImage;
  DateTime createdAt;
  int likeCount;
  
  Comment({
    required this.id,
    required this.username, 
    required this.content, 
    required this.userId,
    this.userProfileImage,
    required this.createdAt,
    this.isLiked = false,
    this.likeCount = 0,
  });
  
  factory Comment.fromFirestore(Map<String, dynamic> data, String id) {
    return Comment(
      id: id,
      username: data['username'] ?? '',
      content: data['content'] ?? '',
      userId: data['userId'] ?? '',
      userProfileImage: data['userProfileImage'],
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      likeCount: data['likeCount'] ?? 0,
      isLiked: false, // Will be set based on likedUsers array
    );
  }
  
  Map<String, dynamic> toFirestore() {
    return {
      'username': username,
      'content': content,
      'userId': userId,
      'userProfileImage': userProfileImage,
      'createdAt': FieldValue.serverTimestamp(),
      'likeCount': likeCount,
      'likedUsers': <String>[], // Initialize empty array for liked users
    };
  }
}