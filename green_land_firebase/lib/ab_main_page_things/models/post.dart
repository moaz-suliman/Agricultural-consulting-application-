import 'package:cloud_firestore/cloud_firestore.dart';
import 'comment.dart';

class PostAttachment {
  String url;
  String type; // 'image', 'pdf', 'doc', etc.
  String? name;
  int? size;
  String? thumbnailUrl; // For non-image files
  
  PostAttachment({
    required this.url,
    required this.type,
    this.name,
    this.size,
    this.thumbnailUrl,
  });
  
  Map<String, dynamic> toMap() {
    return {
      'url': url,
      'type': type,
      'name': name,
      'size': size,
      'thumbnailUrl': thumbnailUrl,
    };
  }
  
  factory PostAttachment.fromMap(Map<String, dynamic> map) {
    return PostAttachment(
      url: map['url'] ?? '',
      type: map['type'] ?? 'image',
      name: map['name'],
      size: map['size'],
      thumbnailUrl: map['thumbnailUrl'],
    );
  }
}

class Post {
  String id;
  String username;
  String content;
  Map<String, int> reactions;
  List<Comment> comments;
  double rating;
  String userType;
  String userId;
  String imageUrl; // Keep for backward compatibility
  List<PostAttachment> attachments; // New field for multiple attachments
  bool isBold;
  bool isItalic;
  String? userProfileImage;
  DateTime? createdAt;
  int? commentCount;
  int? ratingCount;
  int? userRating;
  bool hasUserCommented;
  
  // Added to fix isLiked property issue
  bool _isLiked = false;

  Post({
    required this.id,
    required this.username,
    required this.content,
    required this.reactions,
    required this.userId,
    this.comments = const [],
    this.rating = 0.0,
    this.userType = 'user',
    this.imageUrl = '',
    this.attachments = const [],
    this.isBold = false,
    this.isItalic = false,
    this.userProfileImage,
    this.createdAt,
    this.commentCount = 0,
    this.ratingCount = 0,
    this.userRating,
    this.hasUserCommented = false,
  });

  factory Post.fromFirestore(Map<String, dynamic> data, String id, [List<Comment>? comments]) {
    // Parse attachments if available
    List<PostAttachment> attachments = [];
    if (data['attachments'] != null) {
      try {
        attachments = (data['attachments'] as List)
            .map((item) => PostAttachment.fromMap(item))
            .toList();
      } catch (e) {
        print("Error parsing attachments: $e");
      }
    }
    
    return Post(
      id: id,
      username: data['username'] ?? '',
      content: data['content'] ?? '',
      reactions: Map<String, int>.from(data['reactions'] ?? {'like': 0}),
      comments: comments ?? [],
      rating: (data['rating'] ?? 0).toDouble(),
      userType: data['userType'] ?? 'user',
      userId: data['userId'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      attachments: attachments,
      isBold: data['isBold'] ?? false,
      isItalic: data['isItalic'] ?? false,
      userProfileImage: data['userProfileImage'],
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : null,
      commentCount: data['commentCount'] ?? 0,
      ratingCount: data['ratingCount'] ?? 0,
      hasUserCommented: false,
    );
  }

  // Fix: Properly implemented getter and setter for isLiked
  bool get isLiked => _isLiked;

  set isLiked(bool value) {
    _isLiked = value;
  }

  Map<String, dynamic> toFirestore() {
    return {
      'username': username,
      'content': content,
      'reactions': reactions,
      'rating': rating,
      'userType': userType,
      'userId': userId,
      'imageUrl': imageUrl,
      'attachments': attachments.map((attachment) => attachment.toMap()).toList(),
      'isBold': isBold,
      'isItalic': isItalic,
      'userProfileImage': userProfileImage,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'commentCount': commentCount,
      'ratingCount': ratingCount,
    };
  }
}