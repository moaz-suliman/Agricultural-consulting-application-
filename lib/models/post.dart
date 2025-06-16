// First, update your Post class definition to properly handle imageUrls
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';

class Post {
  String id;
  String username;
  String content;
  Map<String, int> reactions;
  List<Comment> comments;
  double rating;
  String userType;
  String userId;
  List<String> imageUrls; // Main image URLs array
  bool isBold;
  bool isItalic;
  String? userProfileImage;
  DateTime? createdAt;
  int? commentCount;
  int? ratingCount;
  int? userRating;
  bool hasUserCommented;
  List<String> fileUrls;
  List<String> fileNames;

  Post({
    required this.username,
    required this.content,
    required this.reactions,
    this.comments = const [],
    this.id = '',
    this.rating = 0.0,
    this.userType = 'user',
    this.userId = '',
    this.imageUrls = const [], // Initialize with empty list by default
    this.isBold = false,
    this.isItalic = false,
    this.userProfileImage,
    this.createdAt,
    this.commentCount = 0,
    this.ratingCount = 0,
    this.userRating,
    this.hasUserCommented = false,
    this.fileUrls = const [],
    this.fileNames = const [],
  });
}