import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/services/notification_service.dart';
import '../models/post.dart';
import '../models/comment.dart';
import '../utils/string_helper.dart';
import 'file_service.dart';

// Shared cache for post data to reduce duplicated Firestore calls
class PostDataCache {
  static final Map<String, Post> _posts = {};
  static final Map<String, List<Comment>> _comments = {};
  static final Map<String, Map<String, bool>> _userLikes = {};
  static final Map<String, Map<String, int>> _userRatings = {};
  static final Map<String, DateTime> _lastUpdated = {};
  
  // Cache duration in minutes
  static const int _cacheDuration = 5;
  
  // Get a post from cache or return null if not cached/expired
  static Post? getPost(String postId) {
    final lastUpdate = _lastUpdated[postId];
    if (lastUpdate != null && 
        DateTime.now().difference(lastUpdate).inMinutes < _cacheDuration &&
        _posts.containsKey(postId)) {
      return _posts[postId];
    }
    return null;
  }
  
  // Save a post to cache
  static void savePost(Post post) {
    _posts[post.id] = post;
    _lastUpdated[post.id] = DateTime.now();
  }
  
  // Get comments for a post from cache
  static List<Comment>? getComments(String postId) {
    final lastUpdate = _lastUpdated['comments_$postId'];
    if (lastUpdate != null && 
        DateTime.now().difference(lastUpdate).inMinutes < _cacheDuration &&
        _comments.containsKey(postId)) {
      return _comments[postId];
    }
    return null;
  }
  
  // Save comments for a post to cache
  static void saveComments(String postId, List<Comment> comments) {
    _comments[postId] = comments;
    _lastUpdated['comments_$postId'] = DateTime.now();
  }
  
  // Check if a user has liked a post (from cache)
  static bool? getUserLiked(String userId, String postId) {
    final userCache = _userLikes[userId];
    if (userCache != null) {
      return userCache[postId];
    }
    return null;
  }
  
  // Save user like status to cache
  static void saveUserLike(String userId, String postId, bool isLiked) {
    _userLikes.putIfAbsent(userId, () => {});
    _userLikes[userId]![postId] = isLiked;
  }
  
  // Get user rating for a post (from cache)
  static int? getUserRating(String userId, String postId) {
    final userCache = _userRatings[userId];
    if (userCache != null) {
      return userCache[postId];
    }
    return null;
  }
  
  // Save user rating to cache
  static void saveUserRating(String userId, String postId, int rating) {
    _userRatings.putIfAbsent(userId, () => {});
    _userRatings[userId]![postId] = rating;
  }
  
  // Clear cache for a specific post
  static void clearPostCache(String postId) {
    _posts.remove(postId);
    _comments.remove(postId);
    _lastUpdated.remove(postId);
    _lastUpdated.remove('comments_$postId');
    
    // Clear from user likes/ratings
    for (final userId in _userLikes.keys) {
      _userLikes[userId]?.remove(postId);
    }
    
    for (final userId in _userRatings.keys) {
      _userRatings[userId]?.remove(postId);
    }
  }
  
  // Clear all caches
  static void clearAllCaches() {
    _posts.clear();
    _comments.clear();
    _userLikes.clear();
    _userRatings.clear();
    _lastUpdated.clear();
  }
}

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();
  
  // Get user's liked posts IDs (optimized to use a batch query)
  Future<Set<String>> _getUserLikedPostIds(String userId) async {
    try {
      final userLikesDoc = await _firestore.collection('userLikes').doc(userId).get();
      if (userLikesDoc.exists && userLikesDoc.data() != null) {
        return Set<String>.from(userLikesDoc.data()!['likedPosts'] ?? []);
      }
      return {};
    } catch (e) {
      debugPrint("Error getting liked posts: $e");
      return {};
    }
  }

  // Create a new post with multiple attachments
  Future<Post?> createPost(
    Post post, {
    List<File>? files,
    List<File>? imageFiles,
  }) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        debugPrint("Error: No authenticated user");
        return null;
      }

      // Combine all files
      final allFiles = <File>[];
      if (files != null) allFiles.addAll(files);
      if (imageFiles != null) allFiles.addAll(imageFiles);

      // Process attachments if provided
      List<PostAttachment> attachments = [];
      
      if (allFiles.isNotEmpty) {
        debugPrint("Starting upload of ${allFiles.length} files");
        
        // Upload files concurrently for better performance
        final uploadResults = await Future.wait(
          allFiles.map((file) => FileService.uploadFileToImgBB(file))
        );
        
        // Filter out failed uploads
        attachments = uploadResults
            .where((attachment) => attachment != null)
            .cast<PostAttachment>()
            .toList();
            
        // Set main image if needed
        if (post.imageUrl.isEmpty) {
          final firstImage = attachments.firstWhere(
            (a) => a.type == 'image',
            orElse: () => PostAttachment(
              url: '', type: '', name: '', size: 0
            ),
          );
          
          if (firstImage.url.isNotEmpty) {
            post.imageUrl = firstImage.url;
          }
        }
      }

      // Update the post with attachments
      post.attachments = attachments;
      
      // Set creation time if not already set
      post.createdAt = post.createdAt ?? DateTime.now();
      
      // Convert to Firestore data
      final postData = post.toFirestore();
      
      // Add post to Firestore
      final postRef = await _firestore.collection('posts').add(postData);
      
      // Get the new post ID
      final postId = postRef.id;
      
      // Create the Post object with the new ID
      final newPost = Post(
        id: postId,
        username: post.username,
        content: post.content,
        reactions: post.reactions,
        userType: post.userType,
        userId: post.userId,
        imageUrl: post.imageUrl,
        isBold: post.isBold,
        isItalic: post.isItalic,
        userProfileImage: post.userProfileImage,
        createdAt: post.createdAt,
        commentCount: 0,
        ratingCount: 0,
        rating: 0.0,
        userRating: null,
        hasUserCommented: false,
        comments: [],
        attachments: attachments,
      );
      
      // Cache the new post
      PostDataCache.savePost(newPost);
      
      // Get username for notification
      String username = '';
      try {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        if (userDoc.exists && userDoc.data() != null) {
          username = userDoc.data()!['username'] ?? 'مستخدم';
        } else {
          username = 'مستخدم';
        }
      } catch (e) {
        debugPrint("Error fetching username: $e");
        username = 'مستخدم';
      }
      
      // Notify followers about the new post
      _notificationService.notifyFollowersAboutNewPost(
        postId, 
        newPost.content,
        imageUrl: newPost.imageUrl,
      );
      
      return newPost;
    } catch (e) {
      debugPrint("Error creating post: $e");
      throw Exception("Failed to create post: $e");
    }
  }

  // FIXED: Get comments for a post from subcollection
  Future<List<Comment>> getComments(String postId) async {
    try {
      // Check cache first
      final cachedComments = PostDataCache.getComments(postId);
      if (cachedComments != null) {
        return cachedComments;
      }
      
      final commentsSnapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .orderBy('createdAt', descending: false)
          .get();
      
      final userId = _auth.currentUser?.uid;
      
      final comments = commentsSnapshot.docs.map((commentDoc) {
        final data = commentDoc.data();
        final comment = Comment.fromFirestore(data, commentDoc.id);
        
        // Check if current user liked this comment
        if (userId != null) {
          final likedUsers = List<String>.from(data['likedUsers'] ?? []);
          comment.isLiked = likedUsers.contains(userId);
        }
        
        return comment;
      }).toList();
      
      // Cache comments
      PostDataCache.saveComments(postId, comments);
      
      return comments;
    } catch (e) {
      debugPrint('Error getting comments: $e');
      return [];
    }
  }

  // Get post by ID (with caching)
  Future<Post?> getPostById(String postId) async {
    try {
      // Check cache first
      final cachedPost = PostDataCache.getPost(postId);
      if (cachedPost != null) {
        return cachedPost;
      }
      
      // Get post data from Firestore
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      if (!postDoc.exists || postDoc.data() == null) return null;
      
      // Get user ID if logged in
      final userId = _auth.currentUser?.uid;
      
      // Get comments for this post from subcollection
      final comments = await getComments(postId);
      
      // Create post with data from document
      final post = Post.fromFirestore(postDoc.data()!, postId, comments);
      
      // Check if user has liked this post (if logged in)
      if (userId != null) {
        // Check cache first
        final isLiked = PostDataCache.getUserLiked(userId, postId);
        
        if (isLiked != null) {
          post.isLiked = isLiked;
        } else {
          // Query Firestore if not in cache
          final userLikesDoc = await _firestore.collection('userLikes').doc(userId).get();
          if (userLikesDoc.exists && userLikesDoc.data() != null) {
            final likedPostIds = List<String>.from(userLikesDoc.data()!['likedPosts'] ?? []);
            post.isLiked = likedPostIds.contains(postId);
            
            // Update cache
            PostDataCache.saveUserLike(userId, postId, post.isLiked);
          }
        }
        
        // Check if user has rated this post
        final cachedRating = PostDataCache.getUserRating(userId, postId);
        
        if (cachedRating != null) {
          post.userRating = cachedRating;
        } else {
          // Query Firestore if not in cache
          final ratingDoc = await _firestore
              .collection('userRatings')
              .doc(userId)
              .collection('ratings')
              .doc(postId)
              .get();
          
          if (ratingDoc.exists && ratingDoc.data() != null) {
            post.userRating = ratingDoc.data()!['rating'];
            
            // Update cache
            if (post.userRating != null) {
              PostDataCache.saveUserRating(userId, postId, post.userRating!);
            }
          }
        }
        
        // Check if user has commented on this post
        post.hasUserCommented = post.comments.any((comment) => comment.userId == userId);
      }
      
      // Cache the post
      PostDataCache.savePost(post);
      
      return post;
    } catch (e) {
      debugPrint("Error getting post by ID: $e");
      return null;
    }
  }

  Future<List<Post>> getPosts({required int limit, required int startAfterIndex, required int offset}) async {
    try {
      // Check for valid user
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        return [];
      }
      final userId = currentUser.uid;
      
      // Get following users
      Set<String> followingUsers = {};
      try {
        DocumentSnapshot userSnapshot = await _firestore.collection('users').doc(userId).get();
        var userData = userSnapshot.data();
        if (userData is Map<String, dynamic> && userData['following'] is List) {
          List<dynamic> followingList = userData['following'];
          for (var id in followingList) {
            if (id is String) {
              followingUsers.add(id);
            }
          }
        }
      } catch (e) {
        debugPrint("Error getting following users: $e");
      }
      
      // Get liked posts
      Set<String> likedPosts = {};
      try {
        DocumentSnapshot likesSnapshot = await _firestore.collection('userLikes').doc(userId).get();
        var likesData = likesSnapshot.data();
        if (likesData is Map<String, dynamic> && likesData['likedPosts'] is List) {
          List<dynamic> likedList = likesData['likedPosts'];
          for (var id in likedList) {
            if (id is String) {
              likedPosts.add(id);
            }
          }
        }
      } catch (e) {
        debugPrint("Error getting liked posts: $e");
      }
      
      // Query posts with pagination
      Query query = _firestore.collection('posts').orderBy('createdAt', descending: true);
      
      // Handle pagination
      if (startAfterIndex > 0) {
        try {
          // Get document to start after
          var pageSnapshot = await query.limit(startAfterIndex + 1).get();
          if (pageSnapshot.docs.length > startAfterIndex) {
            // Use the last doc as cursor
            query = query.startAfterDocument(pageSnapshot.docs[startAfterIndex - 1]);
          }
        } catch (e) {
          debugPrint("Error setting up pagination: $e");
        }
      }
      
      // Apply limit and get posts
      query = query.limit(limit);
      QuerySnapshot postsSnapshot = await query.get();
      
      if (postsSnapshot.docs.isEmpty) {
        return [];
      }
      
      // Collect post IDs and user IDs
      List<String> postIds = [];
      List<String> userIds = [];
      
      for (var doc in postsSnapshot.docs) {
        postIds.add(doc.id);
        var data = doc.data();
        if (data is Map<String, dynamic> && data['userId'] is String) {
          userIds.add(data['userId'] as String);
        }
      }
      
      // Get unique user IDs
      userIds = userIds.toSet().toList();
      
      // Get user data in one batch
      Map<String, Map<String, dynamic>> usersData = {};
      if (userIds.isNotEmpty) {
        try {
          QuerySnapshot usersSnapshot = await _firestore.collection('users')
              .where(FieldPath.documentId, whereIn: userIds)
              .get();
              
          for (var doc in usersSnapshot.docs) {
            var data = doc.data();
            if (data is Map<String, dynamic>) {
              usersData[doc.id] = data;
            }
          }
        } catch (e) {
          debugPrint("Error fetching user data: $e");
        }
      }
      
      // Get comment counts
      Map<String, int> commentCounts = {};
      if (postIds.length <= 10) { // Only for small batches
        try {
          List<Future<void>> countFutures = [];
          
          for (String postId in postIds) {
            countFutures.add(
              _firestore.collection('posts').doc(postId).collection('comments')
              .count().get().then((snapshot) {
                commentCounts[postId] = snapshot.count ?? 0;
              })
            );
          }
          
          await Future.wait(countFutures);
        } catch (e) {
          debugPrint("Error getting comment counts: $e");
        }
      }
      
      // Get user ratings for posts
      Map<String, int> userRatings = {};
      try {
        QuerySnapshot ratingsSnapshot = await _firestore.collection('userRatings')
            .doc(userId).collection('ratings')
            .where(FieldPath.documentId, whereIn: postIds)
            .get();
            
        for (var doc in ratingsSnapshot.docs) {
          var data = doc.data();
          if (data is Map<String, dynamic> && data['rating'] is int) {
            userRatings[doc.id] = data['rating'] as int;
          }
        }
      } catch (e) {
        debugPrint("Error getting user ratings: $e");
      }
      
      // Create post objects
      List<Post> posts = [];
      
      for (var doc in postsSnapshot.docs) {
        try {
          var data = doc.data();
          if (data is Map<String, dynamic>) {
            // Create post from firestore data with empty comments (will be loaded separately)
            Post post = Post.fromFirestore(data, doc.id, []);
            
            // Ensure reactions map is properly initialized
            Map<String, int> reactions = {};
            if (data['reactions'] is Map) {
              reactions = Map<String, int>.from(data['reactions']);
            }
            // Make sure 'like' key exists with proper value
            reactions['like'] = reactions['like'] ?? 0;
            post.reactions = reactions;
            
            // Apply user data
            if (usersData.containsKey(post.userId)) {
              var userData = usersData[post.userId]!;
              
              if (userData['username'] is String) {
                post.username = userData['username'] as String;
              }
              
              String userType = post.userType;
              if (userData['userType'] is String) {
                userType = userData['userType'] as String;
              } else if (userData['role'] is String) {
                userType = userData['role'] as String;
              }
              
              post.userType = StringHelper.getUserTypeInArabic(userType);
              
              if (userData['profileImageUrl'] is String) {
                post.userProfileImage = userData['profileImageUrl'] as String;
              }
            } else {
              post.userType = StringHelper.getUserTypeInArabic(post.userType);
            }
            
            // Set liked status
            post.isLiked = likedPosts.contains(post.id);
            
            // Set rating
            if (userRatings.containsKey(post.id)) {
              post.userRating = userRatings[post.id];
            }
            
            // Set comment count
            if (commentCounts.containsKey(post.id)) {
              post.commentCount = commentCounts[post.id];
            }
            
            // Cache the post
            PostDataCache.savePost(post);
            
            posts.add(post);
          }
        } catch (e) {
          debugPrint("Error processing post: $e");
          continue;
        }
      }
      
      // Sort posts: followed users first, then by date
      posts.sort((a, b) {
        bool isAFollowed = followingUsers.contains(a.userId);
        bool isBFollowed = followingUsers.contains(b.userId);
        
        if (isAFollowed && !isBFollowed) {
          return -1; // A comes first
        } else if (!isAFollowed && isBFollowed) {
          return 1; // B comes first
        } else {
          // Sort by date
          DateTime aTime = a.createdAt ?? DateTime.now();
          DateTime bTime = b.createdAt ?? DateTime.now();
          return bTime.compareTo(aTime); // Newer first
        }
      });
      
      return posts;
    } catch (e) {
      debugPrint("Error in getPosts: $e");
      return [];
    }
  }

  // Update an existing post with new attachments
  Future<bool> updatePost(
    Post post, {
    String? newContent,
    bool? isBold,
    bool? isItalic,
    String? imageUrl,
    List<File>? newFiles,
    List<PostAttachment>? attachmentsToKeep,
  }) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null || userId != post.userId) {
        return false; // Only the owner can update the post
      }
      
      // Prepare update data
      Map<String, dynamic> updateData = {
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      if (newContent != null) {
        updateData['content'] = newContent;
        post.content = newContent;
      }
      
      if (isBold != null) {
        updateData['isBold'] = isBold;
        post.isBold = isBold;
      }
      
      if (isItalic != null) {
        updateData['isItalic'] = isItalic;
        post.isItalic = isItalic;
      }
      
      if (imageUrl != null) {
        updateData['imageUrl'] = imageUrl;
        post.imageUrl = imageUrl;
      }
      
      // Handle attachments update
      List<PostAttachment> updatedAttachments = [];
      
      // Keep the attachments that should be retained
      if (attachmentsToKeep != null) {
        updatedAttachments.addAll(attachmentsToKeep);
      }
      
      // Upload and add new files (concurrently)
      if (newFiles != null && newFiles.isNotEmpty) {
        final uploadResults = await Future.wait(
          newFiles.map((file) => FileService.uploadFileToImgBB(file))
        );
        
        // Filter successful uploads
        final newAttachments = uploadResults
            .where((a) => a != null)
            .cast<PostAttachment>()
            .toList();
            
        updatedAttachments.addAll(newAttachments);
        
        // If imageUrl is empty but we have a new image attachment, use it as the main image
        if (post.imageUrl.isEmpty && imageUrl == null) {
          for (var attachment in newAttachments) {
            if (attachment.type == 'image') {
              updateData['imageUrl'] = attachment.url;
              post.imageUrl = attachment.url;
              break;
            }
          }
        }
      }
      
      // Update the attachments field
      updateData['attachments'] = updatedAttachments.map((a) => a.toMap()).toList();
      post.attachments = updatedAttachments;
      
      // Update post in Firestore
      await _firestore.collection('posts').doc(post.id).update(updateData);
      
      // Update the cache
      PostDataCache.savePost(post);
      
      return true;
    } catch (e) {
      debugPrint("Error updating post: $e");
      return false;
    }
  }

  // Like or unlike a post (optimized with caching) - UPDATED VERSION
  Future<bool> toggleLikePost(Post post, [bool? currentLikedState]) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;

      // Determine current like state
      bool isCurrentlyLiked;
      if (currentLikedState != null) {
        // Use the provided state (from optimistic update)
        isCurrentlyLiked = currentLikedState;
      } else {
        // Check cache first, then Firestore if needed
        final cachedLikeStatus = PostDataCache.getUserLiked(userId, post.id);
        if (cachedLikeStatus != null) {
          isCurrentlyLiked = cachedLikeStatus;
        } else {
          // Query Firestore to get current state
          final userLikesRef = _firestore.collection('userLikes').doc(userId);
          final userLikesDoc = await userLikesRef.get();
          if (userLikesDoc.exists && userLikesDoc.data() != null) {
            final likedPosts = List<String>.from(userLikesDoc.data()!['likedPosts'] ?? []);
            isCurrentlyLiked = likedPosts.contains(post.id);
          } else {
            isCurrentlyLiked = false;
          }
          // Update cache with the current state
          PostDataCache.saveUserLike(userId, post.id, isCurrentlyLiked);
        }
      }
      
      // Begin a Firestore batch
      final batch = _firestore.batch();
      final userLikesRef = _firestore.collection('userLikes').doc(userId);
      final postRef = _firestore.collection('posts').doc(post.id);
      
      if (isCurrentlyLiked) {
        // User is currently liking, so unlike the post
        batch.update(userLikesRef, {
          'likedPosts': FieldValue.arrayRemove([post.id])
        });
        
        batch.update(postRef, {
          'reactions.like': FieldValue.increment(-1)
        });
        
        // Update cache - user is now NOT liking
        PostDataCache.saveUserLike(userId, post.id, false);
        
      } else {
        // User is currently not liking, so like the post
        batch.set(userLikesRef, {
          'likedPosts': FieldValue.arrayUnion([post.id])
        }, SetOptions(merge: true));
        
        batch.update(postRef, {
          'reactions.like': FieldValue.increment(1)
        });
        
        // Update cache - user is now liking
        PostDataCache.saveUserLike(userId, post.id, true);
        
        // Send notification if not liking own post
        if (post.userId != userId) {
          try {
            final userData = await _firestore.collection('users').doc(userId).get();
            if (userData.data() != null) {
              final username = userData.data()!['username'] ?? 'مستخدم';
              
              // Create notification document in Firestore
              await _firestore.collection('notifications').add({
                'type': 'like',
                'senderId': userId,
                'senderName': username,
                'recipientId': post.userId,
                'postId': post.id,
                'title': 'إعجاب جديد',
                'body': '$username أعجب بمنشورك',
                'postTitle': post.content.length > 50 
                    ? post.content.substring(0, 50) + '...' 
                    : post.content,
                'createdAt': FieldValue.serverTimestamp(),
                'isRead': false,
                'imageUrl': post.imageUrl,
              });
              
              // Also send push notification
              await _notificationService.sendLikeNotification(
                postId: post.id,
                postOwnerId: post.userId,
                postTitle: post.content.length > 50 
                    ? post.content.substring(0, 50) + '...' 
                    : post.content,
                likerName: username,
              );
            }
          } catch (e) {
            debugPrint('Error sending like notification: $e');
          }
        }
      }
      
      // Commit the batch
      await batch.commit();
      
      // Update the post in cache
      PostDataCache.savePost(post);
      
      return true;
      
    } catch (e) {
      debugPrint('Error toggling like: $e');
      return false;
    }
  }

  // UPDATED: Enhanced rating method with improved real-time updates
  Future<bool> ratePost(Post post, int rating) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      // Get previous rating if any
      int? previousRating;
      
      // Check cache first
      previousRating = PostDataCache.getUserRating(userId, post.id);
      
      if (previousRating == null) {
        // Query Firestore if not in cache
        final ratingDoc = await _firestore
            .collection('userRatings')
            .doc(userId)
            .collection('ratings')
            .doc(post.id)
            .get();
            
        if (ratingDoc.exists && ratingDoc.data() != null) {
          previousRating = ratingDoc.data()!['rating'];
        }
      }
      
      // Use transaction for atomic rating updates
// Use transaction for atomic rating updates
     await _firestore.runTransaction((transaction) async {
       // Update user's rating
       final ratingRef = _firestore
           .collection('userRatings')
           .doc(userId)
           .collection('ratings')
           .doc(post.id);
           
       transaction.set(ratingRef, {
         'rating': rating,
         'updatedAt': FieldValue.serverTimestamp()
       });
       
       // Get current post data for accurate calculations
       final postRef = _firestore.collection('posts').doc(post.id);
       final postDoc = await transaction.get(postRef);
       
       if (postDoc.exists && postDoc.data() != null) {
         final postData = postDoc.data()!;
         
         int currentRatingCount = postData['ratingCount'] ?? 0;
         double currentRating = (postData['rating'] ?? 0.0).toDouble();
         double newAverage;
         int newCount = currentRatingCount;
         
         if (previousRating != null) {
           // User is updating their rating
           double ratingSum = currentRating * currentRatingCount;
           ratingSum = ratingSum - previousRating + rating;
           newAverage = currentRatingCount > 0 ? ratingSum / currentRatingCount : 0.0;
         } else {
           // This is a new rating
           double ratingSum = currentRating * currentRatingCount;
           ratingSum += rating;
           newCount = currentRatingCount + 1;
           newAverage = newCount > 0 ? ratingSum / newCount : 0.0;
         }
         
         // Update post with new rating data
         transaction.update(postRef, {
           'rating': newAverage,
           'ratingCount': newCount
         });
         
         // Update local post object
         post.userRating = rating;
         post.rating = newAverage;
         post.ratingCount = newCount;
       }
     });
     
     // Update cache
     PostDataCache.saveUserRating(userId, post.id, rating);
     PostDataCache.savePost(post);
     
     // Send notification if rating another user's post
    if (post.userId != userId) {
      try {
        final userData = await _firestore.collection('users').doc(userId).get();
        if (userData.data() != null) {
          final username = userData.data()!['username'] ?? 'مستخدم';
          
          await _notificationService.sendRatingNotification(
            postId: post.id,
            postOwnerId: post.userId,
            postTitle: post.content.length > 50 
                ? post.content.substring(0, 50) + '...' 
                : post.content,
            raterName: username,
            rating: rating,
          );
        }
      } catch (e) {
        debugPrint('Error sending rating notification: $e');
      }
    }
    
    return true;
  } catch (e) {
    debugPrint('Error rating post: $e');
    return false;
  }
}

// Delete a post
Future<bool> deletePost(String postId) async {
  try {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return false;
    
    // Check if the current user is the post owner
    final postDoc = await _firestore.collection('posts').doc(postId).get();
    if (!postDoc.exists || postDoc.data() == null || postDoc.data()!['userId'] != userId) {
      return false; // Only the owner can delete the post
    }
    
    // Use batched writes for efficiency
    final batch = _firestore.batch();
    
    // Delete the post
    batch.delete(_firestore.collection('posts').doc(postId));
    
    // Get comments to delete from subcollection
    final commentsSnapshot = await _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .get();
    
    // Delete comments (up to 500 in a batch, which is Firestore's limit)
    for (var doc in commentsSnapshot.docs) {
      batch.delete(_firestore.collection('posts')
          .doc(postId)
          .collection('comments')
          .doc(doc.id));
    }
    
    // Commit the batch
    await batch.commit();
    
    // Clear post from cache
    PostDataCache.clearPostCache(postId);
    
    return true;
  } catch (e) {
    debugPrint("Error deleting post: $e");
    return false;
  }
}

// FIXED: Add comment with proper subcollection structure
Future<Comment?> addComment(Post post, String content) async {
  try {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return null;
    
    // Get user data
    final userDoc = await _firestore.collection('users').doc(userId).get();
    final userData = userDoc.data();
    final username = userData?['username'] ?? 'مستخدم';
    final userProfileImage = userData?['profileImageUrl'];
    
    // Create comment data
    final commentData = {
      'content': content,
      'userId': userId,
      'username': username,
      'userProfileImage': userProfileImage,
      'createdAt': FieldValue.serverTimestamp(),
      'likeCount': 0,
      'likedUsers': <String>[],
    };
    
    // Add comment to subcollection
    final commentRef = await _firestore
        .collection('posts')
        .doc(post.id)
        .collection('comments')
        .add(commentData);
    
    // Update post comment count
    await _firestore.collection('posts').doc(post.id).update({
      'commentCount': FieldValue.increment(1),
    });
    
    // Create comment object
    final newComment = Comment(
      id: commentRef.id,
      username: username,
      content: content,
      userId: userId,
      userProfileImage: userProfileImage,
      createdAt: DateTime.now(),
      isLiked: false,
      likeCount: 0,
    );
    
    // Update local post data
    post.comments.add(newComment);
    post.commentCount = (post.commentCount ?? 0) + 1;
    post.hasUserCommented = true;
    
    // Update cache
    PostDataCache.savePost(post);
    
    final cachedComments = PostDataCache.getComments(post.id) ?? [];
    cachedComments.add(newComment);
    PostDataCache.saveComments(post.id, cachedComments);
    
    // Send notification if not commenting on own post
    if (post.userId != userId) {
      try {
        // Create notification document in Firestore
        await _firestore.collection('notifications').add({
          'type': 'comment',
          'senderId': userId,
          'senderName': username,
          'recipientId': post.userId,
          'postId': post.id,
          'title': 'تعليق جديد',
          'body': '$username علق على منشورك',
          'postContent': post.content.length > 50 
              ? post.content.substring(0, 50) + '...' 
              : post.content,
          'commentContent': content.length > 100 
              ? content.substring(0, 100) + '...' 
              : content,
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false,
          'imageUrl': post.imageUrl,
        });
        
        // Also send push notification
        await _notificationService.sendCommentNotification(
          postId: post.id,
          postOwnerId: post.userId,
          postTitle: post.content.length > 50 
              ? post.content.substring(0, 50) + '...' 
              : post.content,
          commenterName: username,
          comment: content,
        );
      } catch (e) {
        debugPrint('Error sending comment notification: $e');
      }
    }
    
    return newComment;
    
  } catch (e) {
    debugPrint('Error adding comment: $e');
    return null;
  }
}

// FIXED: Delete comment from subcollection
Future<bool> deleteComment(Post post, String commentId) async {
  try {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return false;
    
    // Check if the user is the comment owner or post owner
    final commentDoc = await _firestore
        .collection('posts')
        .doc(post.id)
        .collection('comments')  // Access the subcollection
        .doc(commentId)
        .get();
        
    if (!commentDoc.exists || commentDoc.data() == null) return false;
    
    final commentUserId = commentDoc.data()!['userId'];
    final isCommentOwner = commentUserId == userId;
    final isPostOwner = post.userId == userId;
    
    if (!isCommentOwner && !isPostOwner) {
      return false; // Not authorized to delete
    }
    
    // Use transaction for atomic operations
    await _firestore.runTransaction((transaction) async {
      // Delete the comment from subcollection
      transaction.delete(_firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .doc(commentId));
      
      // Update comment count in the post document
      transaction.update(_firestore.collection('posts').doc(post.id), {
        'commentCount': FieldValue.increment(-1)
      });
    });
    
    // Update local post data
    post.comments.removeWhere((comment) => comment.id == commentId);
    post.commentCount = math.max(0, (post.commentCount ?? 1) - 1);
    
    // Check if the user still has any comments on this post
    post.hasUserCommented = post.comments.any((comment) => comment.userId == userId);
    
    // Update cache
    PostDataCache.savePost(post);
    PostDataCache.saveComments(post.id, post.comments);
    
    return true;
  } catch (e) {
    debugPrint("Error deleting comment: $e");
    return false;
  }
}

// FIXED: Update comment in subcollection
Future<bool> updateComment(Post post, String commentId, String newContent) async {
  try {
    final userId = _auth.currentUser?.uid;
    if (userId == null || newContent.isEmpty) return false;
    
    // Check if the user is the comment owner
    final commentDoc = await _firestore
        .collection('posts')
        .doc(post.id)
        .collection('comments')  // Access the subcollection
        .doc(commentId)
        .get();
        
    if (!commentDoc.exists || commentDoc.data() == null || commentDoc.data()!['userId'] != userId) {
      return false; // Not the comment owner
    }
    
    // Update the comment in subcollection
    await _firestore
        .collection('posts')
        .doc(post.id)
        .collection('comments')
        .doc(commentId)
        .update({
      'content': newContent,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    
    // Update local comment data
    final commentIndex = post.comments.indexWhere((c) => c.id == commentId);
    if (commentIndex != -1) {
      post.comments[commentIndex].content = newContent;
    }
    
    // Update cache
    PostDataCache.savePost(post);
    PostDataCache.saveComments(post.id, post.comments);
    
    return true;
  } catch (e) {
    debugPrint("Error updating comment: $e");
    return false;
  }
}

// FIXED: Toggle comment like in subcollection
Future<bool> toggleCommentLike(Post post, Comment comment) async {
  try {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return false;
    
    final commentRef = _firestore
        .collection('posts')
        .doc(post.id)
        .collection('comments')  // Access the subcollection
        .doc(comment.id);
    
    return await _firestore.runTransaction<bool>((transaction) async {
      final commentDoc = await transaction.get(commentRef);
      if (!commentDoc.exists) return false;
      
      final data = commentDoc.data()!;
      final likedUsers = List<String>.from(data['likedUsers'] ?? []);
      final isCurrentlyLiked = likedUsers.contains(userId);
      
      if (isCurrentlyLiked) {
        // Unlike comment
        likedUsers.remove(userId);
        transaction.update(commentRef, {
          'likedUsers': likedUsers,
          'likeCount': FieldValue.increment(-1),
        });
        return false;
      } else {
        // Like comment
        likedUsers.add(userId);
        transaction.update(commentRef, {
          'likedUsers': likedUsers,
          'likeCount': FieldValue.increment(1),
        });
        
        // Send notification if liking someone else's comment
        if (comment.userId != userId) {
          final userDoc = await _firestore.collection('users').doc(userId).get();
          if (userDoc.exists && userDoc.data() != null) {
            final username = userDoc.data()!['username'] ?? 'مستخدم';
            
            await _firestore.collection('notifications').add({
              'type': 'comment_like',
              'senderId': userId,
              'senderName': username,
              'recipientId': comment.userId,
              'postId': post.id,
              'commentId': comment.id,
              'title': 'إعجاب بتعليق',
              'body': '$username أعجب بتعليقك',
              'commentContent': comment.content.length > 100 
                  ? comment.content.substring(0, 100) + '...' 
                  : comment.content,
              'createdAt': FieldValue.serverTimestamp(),
              'isRead': false,
            });
          }
        }
        
        return true;
      }
    });
  } catch (e) {
    debugPrint('Error toggling comment like: $e');
    return comment.isLiked;
  }
}
}