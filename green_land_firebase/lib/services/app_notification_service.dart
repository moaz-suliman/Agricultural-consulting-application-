import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app_badger/flutter_app_badger.dart';

class AppNotificationService {
  static final AppNotificationService _instance = AppNotificationService._internal();
  factory AppNotificationService() => _instance;
  AppNotificationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Check if notification should be sent based on user preferences
  Future<bool> shouldSendNotification(String userId, String type) async {
    try {
      print('Checking notification settings for user: $userId, type: $type'); // Debug log
      
      // Get user preferences
      final preferencesDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .get();
      
      // If there are no preferences set yet, default to true
      if (!preferencesDoc.exists) {
        print('No notification preferences found for user $userId, defaulting to ALLOW');
        return true;
      }
      
      final Map<String, dynamic> preferencesData = preferencesDoc.data() ?? {};
      
      // First check if all notifications are disabled
      final bool allNotificationsEnabled = preferencesData['allNotificationsEnabled'] ?? true;
      if (!allNotificationsEnabled) {
        print('All notifications are disabled for user $userId');
        return false;
      }
      
      // Then check quiet hours if enabled
      final bool quietHoursEnabled = preferencesData['quietHoursEnabled'] ?? false;
      if (quietHoursEnabled) {
        // Check if current time is within quiet hours
        final now = DateTime.now();
        final currentTime = TimeOfDay.fromDateTime(now);
        
        // Parse start and end times
        TimeOfDay? startTime;
        TimeOfDay? endTime;
        
        if (preferencesData['quietHoursStart'] != null) {
          final parts = preferencesData['quietHoursStart'].split(':');
          if (parts.length == 2) {
            startTime = TimeOfDay(
              hour: int.parse(parts[0]),
              minute: int.parse(parts[1]),
            );
          }
        }
        
        if (preferencesData['quietHoursEnd'] != null) {
          final parts = preferencesData['quietHoursEnd'].split(':');
          if (parts.length == 2) {
            endTime = TimeOfDay(
              hour: int.parse(parts[0]),
              minute: int.parse(parts[1]),
            );
          }
        }
        
        if (startTime != null && endTime != null) {
          // Convert to minutes for comparison
          final currentMinutes = currentTime.hour * 60 + currentTime.minute;
          final startMinutes = startTime.hour * 60 + startTime.minute;
          final endMinutes = endTime.hour * 60 + endTime.minute;
          
          // Handle cases where quiet hours cross midnight
          bool isInQuietHours;
          if (startMinutes < endMinutes) {
            // Simple case: start time is before end time (e.g., 14:00 to 18:00)
            isInQuietHours = currentMinutes >= startMinutes && currentMinutes <= endMinutes;
          } else {
            // Complex case: start time is after end time (e.g., 22:00 to 07:00)
            isInQuietHours = currentMinutes >= startMinutes || currentMinutes <= endMinutes;
          }
          
          if (isInQuietHours) {
            print('User $userId is in quiet hours - notification suppressed');
            return false;
          }
        }
      }
      
      // Finally check the specific notification type
      if (preferencesData.containsKey(type)) {
        if (preferencesData[type] is Map<String, dynamic>) {
          final Map<String, dynamic> typePrefs = preferencesData[type];
          final bool enabled = typePrefs['enabled'] ?? true;
          if (!enabled) {
            print('Notification type $type is disabled for user $userId');
            return false;
          }
        } else if (preferencesData[type] is bool) {
          // Handle case where the preference is stored as a direct boolean
          final bool enabled = preferencesData[type];
          if (!enabled) {
            print('Notification type $type is disabled for user $userId (direct boolean)');
            return false;
          }
        }
      }
      
      print('Notification settings check passed for user $userId, type $type - ALLOW notification');
      return true;
    } catch (e) {
      print('Error checking notification preferences: $e');
      // Default to true in case of error to prevent losing notifications
      return true;
    }
  }

  // Helper method to store suppressed notifications
  Future<void> _storeSupressedNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? senderId,
    String? senderName,
    String? actionData,
    String? postId,
    String? postTitle,
    String? commentId,
    String? commentContent,
    int? rating,
  }) async {
    try {
      // Store notification in Firestore for the recipient, but marked as suppressed
      await _firestore.collection('notifications').add({
        'recipientId': userId,
        'senderId': senderId,
        'senderName': senderName,
        'type': type,
        'isRead': true, // Mark as read since it's suppressed
        'isSuppressed': true,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'actionData': actionData,
        'title': title,
        'body': body,
        'postId': postId,
        'postTitle': postTitle,
        'commentId': commentId,
        'commentContent': commentContent,
        'rating': rating,
      });
      
      print('Stored suppressed notification for user $userId of type $type');
    } catch (e) {
      print('Error storing suppressed notification: $e');
    }
  }

  // طريقة جديدة خاصة بإشعارات الاستشارات
  Future<void> sendConsultationNotification({
    required String title,
    required String body,
    required String recipientId,
    required String senderId,
    required String senderName,
    required String type,
    required String actionData,
    required String postTitle,
  }) async {
    if (recipientId == _auth.currentUser?.uid) return; // لا ترسل إشعارًا للنفس

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(recipientId, type);
      if (!shouldSend) {
        print('Notifications of type $type are disabled for user $recipientId');
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: recipientId,
          title: title,
          body: body,
          type: type,
          senderId: senderId,
          senderName: senderName,
          actionData: actionData,
          postTitle: postTitle
        );
        return;
      }

      await _firestore.collection('notifications').add({
        'recipientId': recipientId,
        'senderId': senderId,
        'senderName': senderName,
        'type': type,
        'actionData': actionData,  // معرف الاستشارة للانتقال إليها عند النقر
        'postTitle': postTitle,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'title': title,
        'body': body,
      });

      print("تم إرسال إشعار الاستشارة إلى: $recipientId");
    } catch (e) {
      print("خطأ في إرسال إشعار الاستشارة: $e");
    }
  }

  // Send like notification
  Future<void> sendLikeNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle, 
    required String likerName,
  }) async {
    if (postOwnerId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'like');
      if (!shouldSend) {
        print('Like notifications are disabled for user $postOwnerId');
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: postOwnerId,
          title: 'إعجاب جديد',
          body: 'أعجب $likerName بمنشورك: $postTitle',
          type: 'like',
          senderId: currentUserId,
          senderName: likerName,
          actionData: postId,
          postId: postId,
          postTitle: postTitle
        );
        return;
      }
      
      // Use the provided likerName or get it from Firestore
      String senderName = likerName;
      if (senderName.isEmpty) {
        final currentUser = await _firestore.collection('users').doc(currentUserId).get();
        senderName = currentUser.data()?['username'] ?? 'مستخدم';
      }

      await _firestore.collection('notifications').add({
        'recipientId': postOwnerId,
        'senderId': currentUserId,
        'senderName': senderName,
        'type': 'like',
        'postId': postId,
        'postTitle': postTitle,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': postId, // Add actionData for navigation
        'title': 'إعجاب جديد',
        'body': 'أعجب $senderName بمنشورك: $postTitle',
      });
      
      print("Like notification sent to: $postOwnerId");
    } catch (e) {
      print("Error sending like notification: $e");
    }
  }

  // Send comment notification
  Future<void> sendCommentNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle,
    required String commenterName,
    required String comment,
  }) async {
    if (postOwnerId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'comment');
      if (!shouldSend) {
        print('Comment notifications are disabled for user $postOwnerId');
        
        // Truncate comment if it's too long
        final truncatedComment = comment.length > 50 ? comment.substring(0, 50) + '...' : comment;
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: postOwnerId,
          title: 'تعليق جديد',
          body: 'علق $commenterName على منشورك: $postTitle',
          type: 'comment',
          senderId: currentUserId,
          senderName: commenterName,
          actionData: postId,
          postId: postId,
          postTitle: postTitle,
          commentContent: truncatedComment
        );
        return;
      }
      
      // Truncate comment if it's too long
      final truncatedComment = comment.length > 50 ? comment.substring(0, 50) + '...' : comment;
      
      await _firestore.collection('notifications').add({
        'recipientId': postOwnerId,
        'senderId': currentUserId,
        'senderName': commenterName,
        'type': 'comment',
        'postId': postId,
        'postTitle': postTitle,
        'comment': truncatedComment,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': postId, // Add actionData for navigation
        'title': 'تعليق جديد',
        'body': 'علق $commenterName على منشورك: $postTitle',
      });
      
      print("Comment notification sent to: $postOwnerId");
    } catch (e) {
      print("Error sending comment notification: $e");
    }
  }

  // Send rating notification
  Future<void> sendRatingNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle,
    required int rating, 
    required String raterName,
  }) async {
    if (postOwnerId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'rating');
      if (!shouldSend) {
        print('Rating notifications are disabled for user $postOwnerId');
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: postOwnerId,
          title: 'تقييم جديد',
          body: 'قيم $raterName منشورك بـ $rating نجوم: $postTitle',
          type: 'rating',
          senderId: currentUserId,
          senderName: raterName,
          actionData: postId,
          postId: postId,
          postTitle: postTitle,
          rating: rating
        );
        return;
      }
      
      // Use the provided raterName or get it from Firestore
      String senderName = raterName;
      if (senderName.isEmpty) {
        final currentUser = await _firestore.collection('users').doc(currentUserId).get();
        senderName = currentUser.data()?['username'] ?? 'مستخدم';
      }

      await _firestore.collection('notifications').add({
        'recipientId': postOwnerId,
        'senderId': currentUserId,
        'senderName': senderName,
        'type': 'rating',
        'postId': postId,
        'postTitle': postTitle,
        'rating': rating,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': postId, // Add actionData for navigation
        'title': 'تقييم جديد',
        'body': 'قيم $senderName منشورك بـ $rating نجوم: $postTitle',
      });
      
      print("Rating notification sent to: $postOwnerId");
    } catch (e) {
      print("Error sending rating notification: $e");
    }
  }

  // Send follow notification
  Future<void> sendFollowNotification({
    required String followedUserId,
    required String followerName,
  }) async {
    if (followedUserId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(followedUserId, 'follow');
      if (!shouldSend) {
        print('Follow notifications are disabled for user $followedUserId');
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: followedUserId,
          title: 'متابع جديد',
          body: 'قام $followerName بمتابعتك',
          type: 'follow',
          senderId: currentUserId,
          senderName: followerName,
          actionData: currentUserId
        );
        return;
      }
      
      // Ensure followerName is not empty
      String senderName = followerName;
      if (senderName.isEmpty) {
        final currentUser = await _firestore.collection('users').doc(currentUserId).get();
        senderName = currentUser.data()?['username'] ?? 'مستخدم';
      }
      
      await _firestore.collection('notifications').add({
        'recipientId': followedUserId,
        'senderId': currentUserId,
        'senderName': senderName,
        'type': 'follow',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': currentUserId, // Add actionData for navigation to profile
        'title': 'متابع جديد',
        'body': 'قام $senderName بمتابعتك',
      });
      
      print("Follow notification sent to: $followedUserId");
    } catch (e) {
      print("Error sending follow notification: $e");
    }
  }

  // Send comment like notification
  Future<void> sendCommentLikeNotification({
    required String postId,
    required String commentId,
    required String commentOwnerId,
    required String likerName,
    required String commentContent,
  }) async {
    if (commentOwnerId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(commentOwnerId, 'comment_like');
      if (!shouldSend) {
        print('Comment like notifications are disabled for user $commentOwnerId');
        
        // Truncate comment if it's too long
        final truncatedComment = commentContent.length > 30 
            ? commentContent.substring(0, 30) + '...' 
            : commentContent;
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: commentOwnerId,
          title: 'إعجاب بتعليق',
          body: 'أعجب $likerName بتعليقك: $truncatedComment',
          type: 'comment_like',
          senderId: currentUserId,
          senderName: likerName,
          actionData: postId,
          postId: postId,
          commentId: commentId,
          commentContent: truncatedComment
        );
        return;
      }
      
      // Truncate comment if it's too long
      final truncatedComment = commentContent.length > 30 
          ? commentContent.substring(0, 30) + '...' 
          : commentContent;
      
      await _firestore.collection('notifications').add({
        'recipientId': commentOwnerId,
        'senderId': currentUserId,
        'senderName': likerName,
        'type': 'comment_like',
        'postId': postId,
        'commentId': commentId,
        'commentContent': truncatedComment,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': postId, // Add actionData for navigation
        'title': 'إعجاب بتعليق',
        'body': 'أعجب $likerName بتعليقك: $truncatedComment',
      });
      
      print("Comment like notification sent to: $commentOwnerId");
    } catch (e) {
      print("Error sending comment like notification: $e");
    }
  }

  // Send new post notification
  Future<void> sendNewPostNotification({
    required String postId,
    required String followerId,
    required String creatorName,
    required String postContent,
  }) async {
    if (followerId == _auth.currentUser?.uid) return; // Don't notify self

    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(followerId, 'new_post');
      if (!shouldSend) {
        print('New post notifications are disabled for user $followerId');
        
        // Truncate post content if it's too long
        final truncatedContent = postContent.length > 50 
            ? postContent.substring(0, 50) + '...' 
            : postContent;
        
        // Store as suppressed but don't notify
        await _storeSupressedNotification(
          userId: followerId,
          title: 'منشور جديد',
          body: 'نشر $creatorName منشورًا جديدًا: $truncatedContent',
          type: 'new_post',
          senderId: currentUserId,
          senderName: creatorName,
          actionData: postId,
          postId: postId,
          postTitle: truncatedContent
        );
        return;
      }
      
      // Truncate post content if it's too long
      final truncatedContent = postContent.length > 50 
          ? postContent.substring(0, 50) + '...' 
          : postContent;
      
      await _firestore.collection('notifications').add({
        'recipientId': followerId,
        'senderId': currentUserId,
        'senderName': creatorName,
        'type': 'new_post',
        'postId': postId,
        'postContent': truncatedContent,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': postId, // Add actionData for navigation
        'title': 'منشور جديد',
        'body': 'نشر $creatorName منشورًا جديدًا: $truncatedContent',
      });
      
      print("New post notification sent to follower: $followerId");
    } catch (e) {
      print("Error sending new post notification: $e");
    }
  }
  
  // Method to notify followers about a new post
  Future<void> notifyFollowersAboutNewPost(
    String postId,
    String postContent,
    String creatorName,
  ) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // Get the list of followers for the current user
      final userDocRef = _firestore.collection('users').doc(currentUserId);
      final userDoc = await userDocRef.get();
      
      if (!userDoc.exists) return;
      
      // Get the followers array from the user document
      final followers = userDoc.data()?['followers'] as List<dynamic>? ?? [];
      
      // Truncate post content if too long
      final truncatedContent = postContent.length > 50 
          ? postContent.substring(0, 50) + '...' 
          : postContent;
      
      // Store followers that have notifications enabled
      List<String> enabledFollowers = [];
      
      // Check notification preferences for each follower
      for (final followerId in followers) {
        // Skip if the follower is the current user
        if (followerId == currentUserId) continue;
        
        final shouldSend = await shouldSendNotification(followerId, 'new_post');
        if (shouldSend) {
          enabledFollowers.add(followerId);
        } else {
          // Store suppressed notification
          await _storeSupressedNotification(
            userId: followerId,
            title: 'منشور جديد',
            body: 'نشر $creatorName منشورًا جديدًا: $truncatedContent',
            type: 'new_post',
            senderId: currentUserId,
            senderName: creatorName,
            actionData: postId,
            postId: postId,
            postTitle: truncatedContent
          );
        }
      }
      
      // If no enabled followers, exit early
      if (enabledFollowers.isEmpty) {
        print("No followers with enabled new post notifications");
        return;
      }
      
      // Batch notifications to avoid hitting Firestore limits
      const int maxBatchSize = 500; // Firestore batch limit
      
      for (int i = 0; i < enabledFollowers.length; i += maxBatchSize) {
        final int end = (i + maxBatchSize < enabledFollowers.length) 
            ? i + maxBatchSize 
            : enabledFollowers.length;
        
        final List<String> batch = enabledFollowers.sublist(i, end);
        
        // Create a batch write
        final writeBatch = _firestore.batch();
        
        for (final followerId in batch) {
          final notificationRef = _firestore.collection('notifications').doc();
          
          writeBatch.set(notificationRef, {
            'recipientId': followerId,
            'senderId': currentUserId,
            'senderName': creatorName,
            'type': 'new_post',
            'postId': postId,
            'postContent': truncatedContent,
            'createdAt': FieldValue.serverTimestamp(),
            'isRead': false,
            'actionData': postId, // For navigation
            'title': 'منشور جديد',
            'body': 'نشر $creatorName منشورًا جديدًا: $truncatedContent',
          });
        }
        
        // Commit the batch
        await writeBatch.commit();
      }
      
      print("Notifications sent to ${enabledFollowers.length} followers about new post: $postId");
    } catch (e) {
      print("Error notifying followers about new post: $e");
    }
  }
  
  // وضع علامة على الإشعار كمقروء
  Future<void> markNotificationAsRead(String notificationId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
      });
      
      print("تم وضع علامة على الإشعار كمقروء: $notificationId");
    } catch (e) {
      print("خطأ في وضع علامة على الإشعار كمقروء: $e");
    }
  }
  
  // وضع علامة على جميع الإشعارات كمقروءة
  Future<void> markAllNotificationsAsRead() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      final notificationsQuery = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();
      
      // Create a batch to perform multiple updates
      final batch = _firestore.batch();
      
      for (var doc in notificationsQuery.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      
      await batch.commit();
      
      // Also update app badge
      await FlutterAppBadger.removeBadge();
      
      print("تم وضع علامة على جميع الإشعارات كمقروءة");
    } catch (e) {
      print("خطأ في وضع علامة على جميع الإشعارات كمقروءة: $e");
    }
  }
  
  // حذف إشعار
  Future<void> deleteNotification(String notificationId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      await _firestore.collection('notifications').doc(notificationId).delete();
      
      print("تم حذف الإشعار: $notificationId");
    } catch (e) {
      print("خطأ في حذف الإشعار: $e");
    }
  }
  
  // حذف جميع إشعارات المستخدم
  Future<void> deleteAllNotifications() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      final notificationsQuery = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .get();
      
      // Create a batch to perform multiple deletes
      final batch = _firestore.batch();
      
      for (var doc in notificationsQuery.docs) {
        batch.delete(doc.reference);
      }
      
      await batch.commit();
      
      // Also clear app badge
      await FlutterAppBadger.removeBadge();
      
      print("تم حذف جميع الإشعارات للمستخدم: $userId");
    } catch (e) {
      print("خطأ في حذف جميع الإشعارات: $e");
    }
  }
  
  // الحصول على عدد الإشعارات غير المقروءة
  Future<int?> getUnreadCount() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return 0;
      
      // Check if notifications are enabled globally
      final preferencesDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .get();
      
      if (preferencesDoc.exists) {
        final Map<String, dynamic> preferencesData = preferencesDoc.data() ?? {};
        final bool allNotificationsEnabled = preferencesData['allNotificationsEnabled'] ?? true;
        
        // If notifications are disabled, return 0
        if (!allNotificationsEnabled) {
          await FlutterAppBadger.removeBadge();
          return 0;
        }
      }
      
      final notificationsQuery = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .count()
          .get();
      
      final count = notificationsQuery.count;
      
      // Update app badge
      if (count! > 0) {
        await FlutterAppBadger.updateBadgeCount(count);
      } else {
        await FlutterAppBadger.removeBadge();
      }
      
      return count;
    } catch (e) {
      print("خطأ في الحصول على عدد الإشعارات غير المقروءة: $e");
      return 0;
    }
  }
  
  // Debug method to test notification settings
  Future<void> debugNotificationSettings(String userId) async {
    try {
      print('=== NOTIFICATION SETTINGS DEBUG FOR $userId ===');
      
      // Check notification settings document
      final prefsDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .get();
      
      if (prefsDoc.exists) {
        print('Notification preferences found: ${prefsDoc.data()}');
      } else {
        print('No notification preferences document found!');
      }
      
      // Test some notification types
      final likeEnabled = await shouldSendNotification(userId, 'like');
      final commentEnabled = await shouldSendNotification(userId, 'comment');
      final followEnabled = await shouldSendNotification(userId, 'follow');
      final newPostEnabled = await shouldSendNotification(userId, 'new_post');
      
      print('Should send LIKE notifications: $likeEnabled');
      print('Should send COMMENT notifications: $commentEnabled');
      print('Should send FOLLOW notifications: $followEnabled');
      print('Should send NEW_POST notifications: $newPostEnabled');
      print('=== END DEBUG ===');
    } catch (e) {
      print('Error debugging notification settings: $e');
    }
  }
  
  // Force reset notification settings (for troubleshooting)
  Future<void> resetNotificationSettings(String userId) async {
    try {
      // Create default notification settings
      final Map<String, dynamic> defaultSettings = {
        'allNotificationsEnabled': true,
        'quietHoursEnabled': false,
        'quietHoursStart': '22:00',
        'quietHoursEnd': '07:00',
        'sound': 'صوت افتراضي',
        'like': {'enabled': true},
        'comment': {'enabled': true},
        'follow': {'enabled': true},
        'rating': {'enabled': true},
        'new_post': {'enabled': true},
        'comment_like': {'enabled': true},
        'chat_message': {'enabled': true},
        'chat_image': {'enabled': true},
        'chat_file': {'enabled': true},
        'consultation': {'enabled': true},
        'consultation_status': {'enabled': true},
        'consultation_message': {'enabled': true},
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      // Save to Firestore
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .set(defaultSettings);
      
      print('Notification settings have been reset to defaults for user $userId');
    } catch (e) {
      print('Error resetting notification settings: $e');
    }
  }
}