import 'dart:math' as Math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/services/app_notification_service.dart';

class ProfileUtils {

  /// Extracts follower count from a user document
  static int getFollowerCount(DocumentSnapshot userDoc) {
    int followerCount = 0;
    if (userDoc.exists && userDoc.data() != null) {
      final data = userDoc.data() as Map<String, dynamic>;
      if (data.containsKey('followers')) {
        if (data['followers'] is int) {
          followerCount = data['followers'];
        } else if (data['followers'] is List) {
          followerCount = data['followers'].length;
        } else if (data['followers'] is String) {
          followerCount = int.tryParse(data['followers']) ?? 0;
        }
      } else if (data.containsKey('followersCount') && data['followersCount'] is int) {
        followerCount = data['followersCount'];
      }
    }
    return followerCount;
  }

  /// Extracts following count from a user document
  static int getFollowingCount(DocumentSnapshot userDoc) {
    int followingCount = 0;
    if (userDoc.exists && userDoc.data() != null) {
      final data = userDoc.data() as Map<String, dynamic>;
      if (data.containsKey('following')) {
        if (data['following'] is int) {
          followingCount = data['following'];
        } else if (data['following'] is List) {
          followingCount = data['following'].length;
        } else if (data['following'] is String) {
          followingCount = int.tryParse(data['following']) ?? 0;
        }
      } else if (data.containsKey('followingCount') && data['followingCount'] is int) {
        followingCount = data['followingCount'];
      }
    }
    return followingCount;
  }

  /// Checks if a user is following another user
  static bool checkFollowState(DocumentSnapshot userDoc, String targetUserId) {
    bool isFollowing = false;
    if (userDoc.exists && userDoc.data() != null) {
      final userData = userDoc.data() as Map<String, dynamic>;
      if (userData.containsKey('following') && userData['following'] is List) {
        List<dynamic> following = userData['following'];
        isFollowing = following.contains(targetUserId);
      }
    }
    return isFollowing;
  }



  /// Handle follow operation
  static Future<void> handleFollow(
    DocumentReference currentUserRef,
    DocumentReference targetUserRef,
    int followingCount,
    int followerCount,
    String targetUserId,
    String currentUserId,
    FirebaseFirestore firestore,
    String username
  ) async {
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
      // Update the followers collection - OLD WAY
      await firestore
          .collection('followers')
          .doc(targetUserId)
          .collection('userFollowers')
          .doc(currentUserId)
          .set({'timestamp': FieldValue.serverTimestamp()});
          
      await firestore
          .collection('following')
          .doc(currentUserId)
          .collection('userFollowing')
          .doc(targetUserId)
          .set({'timestamp': FieldValue.serverTimestamp()});
      
      // Create or update followers document - NEW WAY
      final followersDoc = await firestore.collection('followers').doc(targetUserId).get();
      if (followersDoc.exists) {
        await firestore.collection('followers').doc(targetUserId).update({
          'userIds': FieldValue.arrayUnion([currentUserId])
        });
      } else {
        await firestore.collection('followers').doc(targetUserId).set({
          'userIds': [currentUserId]
        });
      }
      
      // Create or update following document - NEW WAY  
      final followingDoc = await firestore.collection('following').doc(currentUserId).get();
      if (followingDoc.exists) {
        await firestore.collection('following').doc(currentUserId).update({
          'userIds': FieldValue.arrayUnion([targetUserId])
        });
      } else {
        await firestore.collection('following').doc(currentUserId).set({
          'userIds': [targetUserId]
        });
      }
    } catch (e) {
      print("Error updating followers/following collections: $e");
    }
    
    // Send follow notification
    try {
      final notificationService = AppNotificationService();
      await notificationService.sendFollowNotification(
        followedUserId: targetUserId,
        followerName: username,
      );
    } catch (e) {
      print("Error sending follow notification: $e");
    }
  }
}