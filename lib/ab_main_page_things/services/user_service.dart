import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/services/notification_service.dart';
import 'dart:math' as Math;
import '../utils/image_helper.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notificationService = NotificationService();

  // Get current user data
  Future<Map<String, dynamic>?> getCurrentUserData() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return null;
      
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return null;
      
      return userDoc.data();
    } catch (e) {
      debugPrint("Error getting user data: $e");
      return null;
    }
  }

  // Get user data by userId
  Future<Map<String, dynamic>?> getUserData(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return null;
      
      return userDoc.data();
    } catch (e) {
      debugPrint("Error getting user data: $e");
      return null;
    }
  }

  // Update profile picture
  Future<String?> updateProfilePicture(File imageFile) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return null;
      
      // Upload image to ImgBB
      final imageUrl = await ImageHelper.uploadImageToImgBB(imageFile);
      if (imageUrl == null) return null;
      
      // Update user profile in Firestore
      await _firestore.collection('users').doc(userId).update({
        'profileImageUrl': imageUrl,
      });
      
      return imageUrl;
    } catch (e) {
      debugPrint("Error updating profile picture: $e");
      return null;
    }
  }

  // Toggle follow status between current user and target user
  Future<bool> toggleFollowUser(String targetUserId) async {
    if (targetUserId.isEmpty || _auth.currentUser?.uid == null) return false;
    final currentUserId = _auth.currentUser!.uid;
    
    // Don't allow following yourself
    if (currentUserId == targetUserId) return false;
    
    try {
      // Check if already following
      final currentUserDoc = await _firestore.collection('users').doc(currentUserId).get();
      final List<dynamic> following = currentUserDoc.data()?['following'] ?? [];
      final bool isFollowing = following.contains(targetUserId);
      
      // Get references to both user documents
      final currentUserRef = _firestore.collection('users').doc(currentUserId);
      final targetUserRef = _firestore.collection('users').doc(targetUserId);
      
      // Get username for notification
      String username = '';
      try {
        if (currentUserDoc.exists && currentUserDoc.data()?['username'] != null) {
          username = currentUserDoc.data()?['username'];
        }
      } catch (e) {
        debugPrint("Error fetching username: $e");
      }
      
      // Get the current followers and following counts
      final targetUserDoc = await targetUserRef.get();
      
      // Extract current follower count as an integer
      int followerCount = 0;
      if (targetUserDoc.exists && targetUserDoc.data() != null) {
        final data = targetUserDoc.data()!;
        if (data.containsKey('followers')) {
          if (data['followers'] is int) {
            followerCount = data['followers'];
          } else if (data['followers'] is List) {
            followerCount = data['followers'].length;
          } else if (data['followers'] is String) {
            followerCount = int.tryParse(data['followers']) ?? 0;
          } else if (data.containsKey('followersCount') && data['followersCount'] is int) {
            followerCount = data['followersCount'];
          }
        } else if (data.containsKey('followersCount') && data['followersCount'] is int) {
          followerCount = data['followersCount'];
        }
      }
      
      // Extract current following count as an integer
      int followingCount = 0;
      if (currentUserDoc.exists && currentUserDoc.data() != null) {
        final data = currentUserDoc.data()!;
        if (data.containsKey('following')) {
          if (data['following'] is int) {
            followingCount = data['following'];
          } else if (data['following'] is List) {
            followingCount = data['following'].length;
          } else if (data['following'] is String) {
            followingCount = int.tryParse(data['following']) ?? 0;
          } else if (data.containsKey('followingCount') && data['followingCount'] is int) {
            followingCount = data['followingCount'];
          }
        } else if (data.containsKey('followingCount') && data['followingCount'] is int) {
          followingCount = data['followingCount'];
        }
      }
      
      if (isFollowing) {
        // Unfollow logic
        
        // Update arrays for relationships
        await currentUserRef.update({
          'following': FieldValue.arrayRemove([targetUserId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayRemove([currentUserId])
        });
        
        // Update integer counts
        await currentUserRef.update({
          'followingCount': Math.max(0, followingCount - 1)
        });
        
        await targetUserRef.update({
          'followersCount': Math.max(0, followerCount - 1)
        });
        
        // Also update the dedicated followers and following collections if they exist
        try {
          // Update the followers collection
          final followersDoc = await _firestore.collection('followers').doc(targetUserId).get();
          if (followersDoc.exists) {
            await _firestore.collection('followers').doc(targetUserId).update({
              'userIds': FieldValue.arrayRemove([currentUserId])
            });
          }
          
          // Update the following collection
          final followingDoc = await _firestore.collection('following').doc(currentUserId).get();
          if (followingDoc.exists) {
            await _firestore.collection('following').doc(currentUserId).update({
              'userIds': FieldValue.arrayRemove([targetUserId])
            });
          }
        } catch (e) {
          debugPrint("Error updating followers/following collections (might not exist): $e");
          // Silently ignore errors as these collections might not exist
        }
        
        return false; // Return not following now
      } else {
        // Follow logic
        
        // Update arrays for relationships
        await currentUserRef.update({
          'following': FieldValue.arrayUnion([targetUserId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayUnion([currentUserId])
        });
        
        // Update integer counts
        await currentUserRef.update({
          'followingCount': followingCount + 1
        });
        
        await targetUserRef.update({
          'followersCount': followerCount + 1
        });
        
        // Also update the dedicated followers and following collections
        try {
          // Create or update followers document for target user
          final followersDoc = await _firestore.collection('followers').doc(targetUserId).get();
          if (followersDoc.exists) {
            await _firestore.collection('followers').doc(targetUserId).update({
              'userIds': FieldValue.arrayUnion([currentUserId])
            });
          } else {
            await _firestore.collection('followers').doc(targetUserId).set({
              'userIds': [currentUserId]
            });
          }
          
          // Create or update following document for current user
          final followingDoc = await _firestore.collection('following').doc(currentUserId).get();
          if (followingDoc.exists) {
            await _firestore.collection('following').doc(currentUserId).update({
              'userIds': FieldValue.arrayUnion([targetUserId])
            });
          } else {
            await _firestore.collection('following').doc(currentUserId).set({
              'userIds': [targetUserId]
            });
          }
        } catch (e) {
          debugPrint("Error updating followers/following collections: $e");
        }
        
        // Send follow notification
        await _notificationService.sendFollowNotification(
          followedUserId: targetUserId,
          followerName: username,
        );
        
        return true; // Return following now
      }
    } catch (e) {
      debugPrint("Error toggling follow status: $e");
      return false;
    }
  }

  // Check if current user is following a specific user
  Future<bool> isFollowingUser(String targetUserId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return false;
      
      final List<dynamic> following = userDoc.data()?['following'] ?? [];
      return following.contains(targetUserId);
    } catch (e) {
      debugPrint("Error checking follow status: $e");
      return false;
    }
  }

  // Get user's followers count
  Future<int> getFollowersCount(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return 0;
      
      final data = userDoc.data()!;
      if (data.containsKey('followersCount') && data['followersCount'] is int) {
        return data['followersCount'];
      } else if (data.containsKey('followers')) {
        if (data['followers'] is List) {
          return data['followers'].length;
        } else if (data['followers'] is int) {
          return data['followers'];
        }
      }
      
      return 0;
    } catch (e) {
      debugPrint("Error getting followers count: $e");
      return 0;
    }
  }

  // Get user's following count
  Future<int> getFollowingCount(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return 0;
      
      final data = userDoc.data()!;
      if (data.containsKey('followingCount') && data['followingCount'] is int) {
        return data['followingCount'];
      } else if (data.containsKey('following')) {
        if (data['following'] is List) {
          return data['following'].length;
        } else if (data['following'] is int) {
          return data['following'];
        }
      }
      
      return 0;
    } catch (e) {
      debugPrint("Error getting following count: $e");
      return 0;
    }
  }

  // Search for users by username or name
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      if (query.isEmpty) return [];
      
      // Convert query to lowercase for case-insensitive search
      final lowerQuery = query.toLowerCase();
      
      // Get all users (this should be paginated in a real app for better performance)
      final snapshot = await _firestore.collection('users').get();
      
      // Filter users whose username or name contains the query
      final results = snapshot.docs
          .map((doc) => doc.data()..addAll({'id': doc.id}))
          .where((data) {
            final username = (data['username'] ?? '').toString().toLowerCase();
            final name = (data['name'] ?? '').toString().toLowerCase();
            return username.contains(lowerQuery) || name.contains(lowerQuery);
          })
          .toList();
      
      return results;
    } catch (e) {
      debugPrint("Error searching users: $e");
      return [];
    }
  }

  // Get user's posts
  Future<List<Map<String, dynamic>>> getUserPosts(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();
      
      return snapshot.docs.map((doc) => doc.data()..addAll({'id': doc.id})).toList();
    } catch (e) {
      debugPrint("Error getting user posts: $e");
      return [];
    }
  }

  // Update user profile data
  Future<bool> updateUserProfile({
    String? name,
    String? username,
    String? bio,
    String? location,
    String? website,
  }) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return false;
      
      // Build update data map with only provided fields
      final Map<String, dynamic> updateData = {};
      
      if (name != null) updateData['name'] = name;
      if (username != null) updateData['username'] = username;
      if (bio != null) updateData['bio'] = bio;
      if (location != null) updateData['location'] = location;
      if (website != null) updateData['website'] = website;
      
      if (updateData.isEmpty) return false; // No fields to update
      
      // Update user profile in Firestore
      await _firestore.collection('users').doc(userId).update(updateData);
      
      return true;
    } catch (e) {
      debugPrint("Error updating user profile: $e");
      return false;
    }
  }

  // Get current username
  Future<String> getCurrentUsername() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return '';
      
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return '';
      
      return userDoc.data()?['username'] ?? '';
    } catch (e) {
      debugPrint("Error getting username: $e");
      return '';
    }
  }

  // Get user's liked posts
  Future<Set<String>> getLikedPosts() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return {};
      
      final userLikesDoc = await _firestore.collection('userLikes').doc(userId).get();
      if (!userLikesDoc.exists) return {};
      
      final likedPostIds = List<String>.from(userLikesDoc.data()?['likedPosts'] ?? []);
      return Set<String>.from(likedPostIds);
    } catch (e) {
      debugPrint("Error loading liked posts: $e");
      return {};
    }
  }

  // Logout user
  Future<void> logout() async {
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint("Error logging out: $e");
    }
  }
}