import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/services/notification_service.dart';
import '../models/post.dart';
import '../models/comment.dart';
import '../utils/string_helper.dart';
import '../services/file_service.dart';

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();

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
      
      // Upload files one by one with better error handling
      for (var i = 0; i < allFiles.length; i++) {
        File file = allFiles[i];
        try {
          debugPrint("Uploading file ${i+1}/${allFiles.length}: ${file.path}");
          final attachment = await FileService.uploadFileToImgBB(file);
          if (attachment != null) {
            attachments.add(attachment);
            debugPrint("File ${i+1} uploaded successfully: ${attachment.url}");
            
            // If no imageUrl is set and this is an image, use it as the main image
            if (post.imageUrl.isEmpty && attachment.type == 'image') {
              post.imageUrl = attachment.url;
            }
          } else {
            debugPrint("Failed to upload file ${i+1}");
          }
        } catch (uploadError) {
          debugPrint("Error uploading file ${i+1}: $uploadError");
          // Continue with other files
        }
      }
    }

    // Update the post with attachments
    post.attachments = attachments;
    
    // Set creation time if not already set
    post.createdAt = post.createdAt ?? DateTime.now();
    
    // Convert to Firestore data
    final postData = post.toFirestore();
    
    debugPrint("Creating post document in Firestore");
    
    // Add post to Firestore
    final postRef = await _firestore.collection('posts').add(postData);
    
    // Get the new post with ID
    final newPost = await getPostById(postRef.id);
    
    if (newPost != null) {
      // Get username for notification
      String username = '';
      try {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        if (userDoc.exists && userDoc.data()?['username'] != null) {
          username = userDoc.data()?['username'];
        } else {
          username = 'مستخدم';
        }
      } catch (e) {
        debugPrint("Error fetching username: $e");
        username = 'مستخدم';
      }
      
      debugPrint("Notifying followers about new post");
      // Notify followers about the new post - pass the imageUrl parameter
      await _notificationService.notifyFollowersAboutNewPost(
        postRef.id, 
        newPost.content,
        imageUrl: newPost.imageUrl,
      );
    }
    
    return newPost;
  } catch (e) {
    debugPrint("Error creating post: $e");
    // Re-throw the error with more context
    throw Exception("Failed to create post: $e");
  }
}

  // Get post by ID
  Future<Post?> getPostById(String postId) async {
    try {
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      if (!postDoc.exists) return null;
      
      // Get comments for this post
      final commentsSnapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .orderBy('createdAt', descending: false)
          .get();
      
      final comments = commentsSnapshot.docs.map((commentDoc) =>
        Comment.fromFirestore(commentDoc.data(), commentDoc.id)
      ).toList();
      
      // Create post with data from document
      return Post.fromFirestore(postDoc.data()!, postId, comments);
    } catch (e) {
      debugPrint("Error getting post by ID: $e");
      return null;
    }
  }

  // Get all posts (modified to handle attachments)
  Future<List<Post>> getPosts() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        return [];
      }
      
      // Get current user's following list
      Set<String> followingUsers = {};
      try {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        if (userDoc.exists && userDoc.data()?['following'] != null) {
          followingUsers = Set<String>.from(userDoc.data()?['following'] ?? []);
        }
      } catch (e) {
        debugPrint("Error loading following users: $e");
      }
      
      // Get posts ordered by creation time
      final snapshot = await _firestore.collection('posts').orderBy('createdAt', descending: true).get();
      
      // Process each post
      final posts = await Future.wait(
        snapshot.docs.map((doc) async {
          // Get comments for each post
          final commentsSnapshot = await _firestore
              .collection('posts')
              .doc(doc.id)
              .collection('comments')
              .orderBy('createdAt', descending: false)
              .get();
              
          final comments = commentsSnapshot.docs.map((commentDoc) =>
            Comment.fromFirestore(commentDoc.data(), commentDoc.id)
          ).toList();
          
          // Create post with data from document
          Post post = Post.fromFirestore(doc.data(), doc.id, comments);
          
          // Get latest username and userType from user document
          try {
            final userDoc = await _firestore.collection('users').doc(post.userId).get();
            if (userDoc.exists) {
              final userData = userDoc.data();
              if (userData != null && userData['username'] != null) {
                post.username = userData['username'];
              }
              if (userData != null && (userData['userType'] != null || userData['role'] != null)) {
                String userType = userData['userType'] ?? userData['role'] ?? post.userType;
                // Translate userType to Arabic before storing in post
                post.userType = StringHelper.getUserTypeInArabic(userType);
              }
            }
          } catch (e) {
            debugPrint("Error fetching user data for post: $e");
            // Continue with existing post data, but translate the userType to Arabic
            post.userType = StringHelper.getUserTypeInArabic(post.userType);
          }
          
          // Check if user has liked this post
          final userLikesDoc = await _firestore.collection('userLikes').doc(userId).get();
          if (userLikesDoc.exists) {
            final likedPostIds = List<String>.from(userLikesDoc.data()?['likedPosts'] ?? []);
            if (likedPostIds.contains(post.id)) {
              // This is a liked post
              // We'll create a Set of liked post IDs in the calling class
            }
          }
          
          // Check if user has rated this post
          final ratingDoc = await _firestore
              .collection('posts')
              .doc(post.id)
              .collection('ratings')
              .doc(userId)
              .get();
          
          if (ratingDoc.exists && ratingDoc.data()?['rating'] != null) {
            post.userRating = ratingDoc.data()?['rating'];
          }
          
          // Check if user has commented on this post
          post.hasUserCommented = post.comments.any((comment) => comment.userId == userId);
          
          return post;
        })
      );
      
      // Sort posts: first posts from followed users, then others
      posts.sort((a, b) {
        final isAFollowed = followingUsers.contains(a.userId);
        final isBFollowed = followingUsers.contains(b.userId);
          
        if (isAFollowed && !isBFollowed) {
          return -1; // A comes first
        } else if (!isAFollowed && isBFollowed) {
          return 1; // B comes first
        } else {
          // Both are followed or both are not followed, sort by date
          final aTime = a.createdAt ?? DateTime.now();
          final bTime = b.createdAt ?? DateTime.now();
          return bTime.compareTo(aTime); // Newer posts first
        }
      });
      
      return posts;
    } catch (e) {
      debugPrint("Error loading posts: $e");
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
      
      // Upload and add new files
      if (newFiles != null && newFiles.isNotEmpty) {
        final newAttachments = await FileService.uploadMultipleFiles(newFiles);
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
      
      return true;
    } catch (e) {
      debugPrint("Error updating post: $e");
      return false;
    }
  }

  // The remaining methods from the original code remain unchanged
  // Like or unlike a post
   Future<bool> toggleLikePost(Post post) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;

      // Get the user's liked posts document
      final userLikesRef = _firestore.collection('userLikes').doc(userId);
      final userLikesDoc = await userLikesRef.get();
      
      List<String> likedPosts = [];
      if (userLikesDoc.exists) {
        likedPosts = List<String>.from(userLikesDoc.data()?['likedPosts'] ?? []);
      }
      
      bool isLiked = likedPosts.contains(post.id);
      
      if (isLiked) {
        // Unlike the post
        likedPosts.remove(post.id);
        
        // Update post reactions
        await _firestore.collection('posts').doc(post.id).update({
          'reactions.like': FieldValue.increment(-1)
        });
      } else {
        // Like the post
        likedPosts.add(post.id);
        
        // Update post reactions
        await _firestore.collection('posts').doc(post.id).update({
          'reactions.like': FieldValue.increment(1)
        });
        
        // Send notification if not liking own post
        if (post.userId != userId) {
          final userData = await _firestore.collection('users').doc(userId).get();
          final username = userData.data()?['username'] ?? 'مستخدم';
          
          await _notificationService.sendLikeNotification(
            postId: post.id,
            postOwnerId: post.userId,
            postTitle: post.content.length > 50 
                ? post.content.substring(0, 50) + '...' 
                : post.content,
            likerName: username,
          );
        }
      }
      
      // Update user's liked posts
      await userLikesRef.set({
        'likedPosts': likedPosts
      }, SetOptions(merge: true));
      
      return !isLiked;
    } catch (e) {
      debugPrint('Error toggling like: $e');
      return false;
    }
  }

  // Rate a post
  Future<bool> ratePost(Post post, int rating) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      // Update user's rating
      await _firestore
          .collection('userRatings')
          .doc(userId)
          .collection('ratings')
          .doc(post.id)
          .set({
        'rating': rating,
        'updatedAt': FieldValue.serverTimestamp()
      });
      
      // Get all ratings for this post
      final ratingsSnapshot = await _firestore
          .collection('userRatings')
          .where('postId', isEqualTo: post.id)
          .get();
      
      // Calculate new average
      int totalRating = 0;
      int count = 0;
      
      for (var doc in ratingsSnapshot.docs) {
        totalRating += doc.data()['rating'] as int;
        count++;
      }
      
      double averageRating = count > 0 ? totalRating / count : 0.0;
      
      // Update post with new rating
      await _firestore.collection('posts').doc(post.id).update({
        'rating': averageRating,
        'ratingCount': count,
      });
      
      // Send notification if not rating own post
      if (post.userId != userId) {
        final userData = await _firestore.collection('users').doc(userId).get();
        final username = userData.data()?['username'] ?? 'مستخدم';
        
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
      if (!postDoc.exists || postDoc.data()?['userId'] != userId) {
        return false; // Only the owner can delete the post
      }
      
      // Delete the post
      await _firestore.collection('posts').doc(postId).delete();
      
      // Also delete associated collections (comments, ratings)
      // Note: This should ideally be done with a Cloud Function in production
      // to ensure all related data is properly deleted
      
      // Delete comments
      final commentsSnapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .get();
      
      for (var doc in commentsSnapshot.docs) {
        await _firestore
            .collection('posts')
            .doc(postId)
            .collection('comments')
            .doc(doc.id)
            .delete();
      }
      
      // Delete ratings
      final ratingsSnapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('ratings')
          .get();
      
      for (var doc in ratingsSnapshot.docs) {
        await _firestore
            .collection('posts')
            .doc(postId)
            .collection('ratings')
            .doc(doc.id)
            .delete();
      }
      
      return true;
    } catch (e) {
      debugPrint("Error deleting post: $e");
      return false;
    }
  }

// Add comment to post
  Future<Comment?> addComment(Post post, String content) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return null;
      
      // Get user data
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final username = userDoc.data()?['username'] ?? 'مستخدم';
      
      // Create comment
      final commentData = {
        'content': content,
        'userId': userId,
        'username': username,
        'createdAt': FieldValue.serverTimestamp(),
        'isLiked': false,
        'likeCount': 0,
      };
      
      // Add comment to post
      final commentRef = await _firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .add(commentData);
      
      // Update comment count
      await _firestore.collection('posts').doc(post.id).update({
        'commentCount': FieldValue.increment(1)
      });
      
      // Send notification if not commenting on own post
      if (post.userId != userId) {
        await _notificationService.sendCommentNotification(
          postId: post.id,
          postOwnerId: post.userId,
          postTitle: post.content.length > 50 
              ? post.content.substring(0, 50) + '...' 
              : post.content,
          commenterName: username,
          comment: content,
        );
      }
      
      return Comment(
        id: commentRef.id,
        username: username,
        content: content,
        userId: userId,
        createdAt: DateTime.now(),
        isLiked: false,
        likeCount: 0,
      );
      
    } catch (e) {
      debugPrint('Error adding comment: $e');
      return null;
    }
  }


  // Delete a comment
  Future<bool> deleteComment(Post post, String commentId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      // Check if the user is the comment owner
      final commentDoc = await _firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .doc(commentId)
          .get();
          
      if (!commentDoc.exists || commentDoc.data()?['userId'] != userId) {
        // Allow post owner to delete comments on their post as well
        if (post.userId != userId) {
          return false; // Not the comment owner or post owner
        }
      }
      
      // Delete the comment
      await _firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .doc(commentId)
          .delete();
      
      // Update comment count in the post document
      await _firestore.collection('posts').doc(post.id).update({
        'commentCount': FieldValue.increment(-1)
      });
      
      // Update post data
      post.comments.removeWhere((comment) => comment.id == commentId);
      post.commentCount = (post.commentCount ?? 1) - 1;
      
      // Check if the user still has any comments on this post
      final stillHasComments = post.comments.any((comment) => comment.userId == userId);
      post.hasUserCommented = stillHasComments;
      
      return true;
    } catch (e) {
      debugPrint("Error deleting comment: $e");
      return false;
    }
  }

  // Update a comment
  Future<bool> updateComment(Post post, String commentId, String newContent) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null || newContent.isEmpty) return false;
      
      // Check if the user is the comment owner
      final commentDoc = await _firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .doc(commentId)
          .get();
          
      if (!commentDoc.exists || commentDoc.data()?['userId'] != userId) {
        return false; // Not the comment owner
      }
      
      // Update the comment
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
      
      return true;
    } catch (e) {
      debugPrint("Error updating comment: $e");
      return false;
    }
  }

  // Toggle like on a comment
 Future<bool> toggleCommentLike(Post post, Comment comment) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      // Get current like status
      final commentRef = _firestore
          .collection('posts')
          .doc(post.id)
          .collection('comments')
          .doc(comment.id);
      
      final commentDoc = await commentRef.get();
      final List<String> likedBy = List<String>.from(commentDoc.data()?['likedBy'] ?? []);
      
      bool isLiked = likedBy.contains(userId);
      
      if (isLiked) {
        // Unlike comment
        likedBy.remove(userId);
        await commentRef.update({
          'likedBy': likedBy,
          'likeCount': FieldValue.increment(-1),
        });
      } else {
        // Like comment
        likedBy.add(userId);
        await commentRef.update({
          'likedBy': likedBy,
          'likeCount': FieldValue.increment(1),
        });
        
        // Send notification if not liking own comment
        if (comment.userId != userId) {
          final userData = await _firestore.collection('users').doc(userId).get();
          final username = userData.data()?['username'] ?? 'مستخدم';
          
          await _notificationService.sendCommentLikeNotification(
            postId: post.id,
            commentId: comment.id,
            commentOwnerId: comment.userId,
            likerName: username,
            commentContent: comment.content,
          );
        }
      }
      
      return !isLiked;
    } catch (e) {
      debugPrint('Error toggling comment like: $e');
      return false;
    }
  }

  

}