import 'dart:convert';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_app_badger/flutter_app_badger.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rxdart/rxdart.dart';
import 'package:flutter/material.dart';

// Import your services
import '../notification_analytics.dart';
import '../services/deep_link_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Using BehaviorSubject to cache the latest value and emit it immediately to new subscribers
  final BehaviorSubject<int> _unreadNotificationsSubject = BehaviorSubject<int>.seeded(0);
  
  // Getter for the unread notification count stream
  Stream<int> get unreadNotificationCount => _unreadNotificationsSubject.stream;
  
  // Getter for the current unread count
  int get currentUnreadCount => _unreadNotificationsSubject.value;

  // Initialize notification settings
  Future<void> initialize() async {
    // Configure notification sound
    await _configureAndroidChannel();
    
    // Request permission for iOS devices
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    
    // Set up Android notification channel
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'green_land_channel',
      'إشعارات جرين لاند',
      description: 'إشعارات من تطبيق جرين لاند',
      importance: Importance.max,
    );
    
    // Create the Android notification channel
    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
    
    // Initialize local notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    final DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    final InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    
    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification tap
        _handleNotificationResponse(response);
      },
    );
    
    // Get FCM token
    String? token = await _messaging.getToken();
    if (token != null) {
      // Save the token to Firestore for the current user
      await _saveTokenToFirestore(token);
    }
    
    // Listen for token refresh
    _messaging.onTokenRefresh.listen(_saveTokenToFirestore);
    
    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    
    // Handle background/terminated messages
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
    
    // Check for initial message (app opened from terminated state)
    RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleBackgroundMessage(initialMessage);
    }
    
    // Set up interacted message handling
    await setupInteractedMessage();
    
    // Start listening for unread notification count changes
    _startListeningToUnreadCount();
    
    // Set initial badge count on app startup
    await _updateAppBadgeCount();
  }

  // --------- UPDATED METHODS FOR NOTIFICATION PREFERENCE INTEGRATION ----------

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

  // Store suppressed notification in Firestore
  Future<void> _storeSuppressedNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? senderId,
    String? senderName,
    String? actionData,
    String? actionUserId,
    String? postId,
    String? postTitle,
    String? commentId,
    String? commentContent,
    int? rating,
  }) async {
    try {
      // Generate a unique notification ID
      final String notificationId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Store notification in Firestore for the recipient, but marked as suppressed
      await _firestore.collection('notifications').add({
        'id': notificationId,
        'title': title,
        'body': body,
        'type': type,
        'isRead': true, // Mark as read since it's suppressed
        'isSuppressed': true,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': userId,
        'senderId': senderId,
        'senderName': senderName,
        'actionData': actionData,
        'actionUserId': actionUserId,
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

  // Send like notification - UPDATED
  Future<void> sendLikeNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle,
    required String likerName,
  }) async {
    try {
      // Don't send notifications to yourself
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || currentUserId == postOwnerId) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'like');
      if (!shouldSend) {
        print('Like notifications are disabled for user $postOwnerId');
        
        // Store as suppressed but don't notify
        await _storeSuppressedNotification(
          userId: postOwnerId,
          title: 'إعجاب جديد',
          body: 'أعجب $likerName بمنشورك: $postTitle',
          type: 'like',
          senderId: currentUserId,
          senderName: likerName,
          actionData: postId,
          actionUserId: currentUserId,
          postId: postId,
          postTitle: postTitle
        );
        return;
      }
      
      final title = 'إعجاب جديد';
      final body = 'أعجب $likerName بمنشورك: $postTitle';
      
      // Send the notification
      await sendNotification(
        userId: postOwnerId,
        title: title,
        body: body,
        type: 'like',
        senderId: currentUserId,
        senderName: likerName,
        actionData: postId,
        actionUserId: currentUserId,
      );
      
      print('تم إرسال إشعار إعجاب للمستخدم $postOwnerId');
    } catch (e) {
      print("Error sending like notification: $e");
    }
  }
  
  // Send comment notification - UPDATED
  Future<void> sendCommentNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle,
    required String commenterName,
    required String comment,
  }) async {
    try {
      // Don't send notifications to yourself
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || currentUserId == postOwnerId) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'comment');
      if (!shouldSend) {
        print('Comment notifications are disabled for user $postOwnerId');
        
        // Truncate comment if it's too long
        final truncatedComment = comment.length > 50 ? comment.substring(0, 50) + '...' : comment;
        
        // Store as suppressed but don't notify
        await _storeSuppressedNotification(
          userId: postOwnerId,
          title: 'تعليق جديد',
          body: 'علق $commenterName على منشورك: $postTitle',
          type: 'comment',
          senderId: currentUserId,
          senderName: commenterName,
          actionData: postId,
          actionUserId: currentUserId,
          postId: postId,
          postTitle: postTitle,
          commentContent: truncatedComment
        );
        return;
      }
      
      // Truncate comment if it's too long
      String commentPreview = '';
      if (comment.isNotEmpty) {
        commentPreview = comment.length > 20 
            ? '${comment.substring(0, 20)}...' 
            : comment;
      }
      
      final title = 'تعليق جديد';
      final body = 'علق $commenterName على منشورك: $postTitle';
      
      // Send the notification
      await sendNotification(
        userId: postOwnerId,
        title: title,
        body: body,
        type: 'comment',
        senderId: currentUserId,
        senderName: commenterName,
        actionData: postId,
        actionUserId: currentUserId,
      );
      
      print('تم إرسال إشعار تعليق للمستخدم $postOwnerId');
    } catch (e) {
      print("Error sending comment notification: $e");
    }
  }
  
  // Send comment like notification - UPDATED
  Future<void> sendCommentLikeNotification({
    required String postId,
    required String commentId,
    required String commentOwnerId,
    required String likerName,
    required String commentContent,
  }) async {
    try {
      // Don't send notifications to yourself
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || currentUserId == commentOwnerId) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(commentOwnerId, 'comment_like');
      if (!shouldSend) {
        print('Comment like notifications are disabled for user $commentOwnerId');
        
        // Truncate comment if it's too long
        final truncatedComment = commentContent.length > 30 
            ? commentContent.substring(0, 30) + '...' 
            : commentContent;
        
        // Store as suppressed but don't notify
        await _storeSuppressedNotification(
          userId: commentOwnerId,
          title: 'إعجاب بتعليق',
          body: 'أعجب $likerName بتعليقك: $truncatedComment',
          type: 'comment_like',
          senderId: currentUserId,
          senderName: likerName,
          actionData: postId,
          actionUserId: currentUserId,
          postId: postId,
          commentId: commentId,
          commentContent: truncatedComment
        );
        return;
      }
      
      // Truncate comment if it's too long
      String commentPreview = '';
      if (commentContent.isNotEmpty) {
        commentPreview = commentContent.length > 20 
            ? '${commentContent.substring(0, 20)}...' 
            : commentContent;
      }
      
      final title = 'إعجاب بتعليق';
      final body = 'أعجب $likerName بتعليقك: $commentPreview';
      
      // Send the notification
      await sendNotification(
        userId: commentOwnerId,
        title: title,
        body: body,
        type: 'comment_like',
        senderId: currentUserId,
        senderName: likerName,
        actionData: postId,
        actionUserId: currentUserId,
      );
      
      print('تم إرسال إشعار إعجاب بتعليق للمستخدم $commentOwnerId');
    } catch (e) {
      print("Error sending comment like notification: $e");
    }
  }
  
  // Send rating notification - UPDATED
  Future<void> sendRatingNotification({
    required String postId,
    required String postOwnerId,
    required String postTitle,
    required String raterName,
    required int rating,
  }) async {
    try {
      // Don't send notifications to yourself
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || currentUserId == postOwnerId) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(postOwnerId, 'rating');
      if (!shouldSend) {
        print('Rating notifications are disabled for user $postOwnerId');
        
        // Store as suppressed but don't notify
        await _storeSuppressedNotification(
          userId: postOwnerId,
          title: 'تقييم جديد',
          body: 'قيم $raterName منشورك بـ $rating نجوم: $postTitle',
          type: 'rating',
          senderId: currentUserId,
          senderName: raterName,
          actionData: postId,
          actionUserId: currentUserId,
          postId: postId,
          postTitle: postTitle,
          rating: rating
        );
        return;
      }
      
      final title = 'تقييم جديد';
      final body = 'قيم $raterName منشورك بـ $rating نجوم: $postTitle';
      
      // Send the notification
      await sendNotification(
        userId: postOwnerId,
        title: title,
        body: body,
        type: 'rating',
        senderId: currentUserId,
        senderName: raterName,
        actionData: postId,
        actionUserId: currentUserId,
      );
      
      print('تم إرسال إشعار تقييم للمستخدم $postOwnerId');
    } catch (e) {
      print("Error sending rating notification: $e");
    }
  }
  
  // Send follow notification - UPDATED
  Future<void> sendFollowNotification({
    required String followedUserId,
    required String followerName,
  }) async {
    try {
      // Don't send notifications to yourself
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || currentUserId == followedUserId) return;
      
      // Check if user has enabled this notification type
      final shouldSend = await shouldSendNotification(followedUserId, 'follow');
      if (!shouldSend) {
        print('Follow notifications are disabled for user $followedUserId');
        
        // Store as suppressed but don't notify
        await _storeSuppressedNotification(
          userId: followedUserId,
          title: 'متابع جديد',
          body: 'قام $followerName بمتابعتك',
          type: 'follow',
          senderId: currentUserId,
          senderName: followerName,
          actionData: currentUserId,
          actionUserId: currentUserId
        );
        return;
      }
      
      final title = 'متابع جديد';
      final body = 'قام $followerName بمتابعتك';
      
      // Send the notification
      await sendNotification(
        userId: followedUserId,
        title: title,
        body: body,
        type: 'follow',
        senderId: currentUserId,
        senderName: followerName,
        actionData: currentUserId, // Link to follower's profile
        actionUserId: currentUserId,
      );
      
      print('تم إرسال إشعار متابعة للمستخدم $followedUserId');
    } catch (e) {
      print("Error sending follow notification: $e");
    }
  }

  // Send consultation notification to agricultural engineer - UPDATED
  Future<void> sendConsultationNotification({
    required String engineerId,
    required String farmerId,
    required String farmerName,
    required String consultationId,
    required String consultationTitle,
  }) async {
    // Don't send notifications to yourself
    if (engineerId == farmerId) return;
    
    // Check if engineer has enabled this notification type
    final shouldSend = await shouldSendNotification(engineerId, 'consultation');
    if (!shouldSend) {
      print('Consultation notifications are disabled for user $engineerId');
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: engineerId,
        title: 'استشارة جديدة',
        body: 'قام $farmerName بإرسال استشارة جديدة: $consultationTitle',
        type: 'consultation',
        senderId: farmerId,
        senderName: farmerName,
        actionData: consultationId,
        actionUserId: farmerId
      );
      return;
    }
    
    try {
      final title = 'استشارة جديدة';
      final body = 'قام $farmerName بإرسال استشارة جديدة: $consultationTitle';
      
      await sendNotification(
        userId: engineerId,
        title: title,
        body: body,
        type: 'consultation',
        senderId: farmerId,
        senderName: farmerName,
        actionData: consultationId,
        actionUserId: farmerId,
      );
      
      print('تم إرسال إشعار استشارة للمهندس $engineerId');
    } catch (e) {
      print('خطأ في إرسال إشعار الاستشارة: $e');
    }
  }

  // Send consultation status update notification to farmer - UPDATED
  Future<void> sendConsultationStatusNotification({
    required String farmerId,
    required String engineerId,
    required String engineerName,
    required String consultationId,
    required String consultationTitle,
    required String status,
  }) async {
    // Don't send notifications to yourself
    if (farmerId == engineerId) return;
    
    // Check if farmer has enabled this notification type
    final shouldSend = await shouldSendNotification(farmerId, 'consultation_status');
    if (!shouldSend) {
      print('Consultation status notifications are disabled for user $farmerId');
      
      String title;
      String body;
      
      switch (status) {
        case 'قيد التقدم':
          title = 'تم قبول الاستشارة';
          body = 'قام المهندس $engineerName بقبول استشارتك: $consultationTitle';
          break;
        case 'تم رفضها':
          title = 'تم رفض الاستشارة';
          body = 'قام المهندس $engineerName برفض استشارتك: $consultationTitle';
          break;
        case 'مكتملة':
          title = 'تم إنهاء الاستشارة';
          body = 'قام المهندس $engineerName بإنهاء استشارتك: $consultationTitle';
          break;
        default:
          title = 'تحديث الاستشارة';
          body = 'تم تحديث حالة استشارتك: $consultationTitle';
      }
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: farmerId,
        title: title,
        body: body,
        type: 'consultation_status',
        senderId: engineerId,
        senderName: engineerName,
        actionData: consultationId,
        actionUserId: engineerId
      );
      return;
    }
    
    try {
      String title;
      String body;
      
      switch (status) {
        case 'قيد التقدم':
          title = 'تم قبول الاستشارة';
          body = 'قام المهندس $engineerName بقبول استشارتك: $consultationTitle';
          break;
        case 'تم رفضها':
          title = 'تم رفض الاستشارة';
          body = 'قام المهندس $engineerName برفض استشارتك: $consultationTitle';
          break;
        case 'مكتملة':
          title = 'تم إنهاء الاستشارة';
          body = 'قام المهندس $engineerName بإنهاء استشارتك: $consultationTitle';
          break;
        default:
          title = 'تحديث الاستشارة';
          body = 'تم تحديث حالة استشارتك: $consultationTitle';
      }
      
      await sendNotification(
        userId: farmerId,
        title: title,
        body: body,
        type: 'consultation_status',
        senderId: engineerId,
        senderName: engineerName,
        actionData: consultationId,
        actionUserId: engineerId,
      );
      
      print('تم إرسال إشعار تحديث استشارة للمزارع $farmerId');
    } catch (e) {
      print('خطأ في إرسال إشعار تحديث الاستشارة: $e');
    }
  }

  // Send notification when a new message is sent in a consultation - UPDATED
  Future<void> sendConsultationMessageNotification({
    required String recipientId,
    required String senderId,
    required String senderName,
    required String consultationId,
    required String consultationTitle,
    required String message,
  }) async {
    // Don't send notifications to yourself
    if (recipientId == senderId) return;
    
    // Check if recipient has enabled this notification type
    final shouldSend = await shouldSendNotification(recipientId, 'consultation_message');
    if (!shouldSend) {
      print('Consultation message notifications are disabled for user $recipientId');
      
      // Truncate message if it's too long
      final truncatedMessage = message.length > 50 
          ? '${message.substring(0, 50)}...' 
          : message;
      
      final title = 'رسالة جديدة من $senderName';
      final body = '$truncatedMessage - $consultationTitle';
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: recipientId,
        title: title,
        body: body,
        type: 'consultation_message',
        senderId: senderId,
        senderName: senderName,
        actionData: consultationId,
        actionUserId: senderId,
        commentContent: truncatedMessage
      );
      return;
    }
    
    try {
      // Truncate message if it's too long
      final truncatedMessage = message.length > 50 
          ? '${message.substring(0, 50)}...' 
          : message;
      
      final title = 'رسالة جديدة من $senderName';
      final body = '$truncatedMessage - $consultationTitle';
      
      await sendNotification(
        userId: recipientId,
        title: title,
        body: body,
        type: 'consultation_message',
        senderId: senderId,
        senderName: senderName,
        actionData: consultationId,
        actionUserId: senderId,
      );
      
      print('تم إرسال إشعار رسالة استشارة للمستخدم $recipientId');
    } catch (e) {
      print('خطأ في إرسال إشعار رسالة الاستشارة: $e');
    }
  }

  // Send notification to a specific user - UPDATED
  Future<void> sendNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? senderId,
    String? senderName,
    String? actionData,
    String? actionUserId,
  }) async {
    // Get current user ID
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    
    // Auto-set senderId if not provided
    senderId = senderId ?? currentUserId;
    
    // Auto-set actionUserId if not provided
    actionUserId = actionUserId ?? currentUserId;
    
    // Don't send notifications to yourself
    if (userId == currentUserId) {
      print('تخطي الإشعار للنفس');
      return;
    }
    
    // Don't send notifications for actions performed by the recipient
    if (actionUserId == userId) {
      print('تخطي الإشعار للإجراء الذي قام به المستلم');
      return;
    }
    
    // Check if user has enabled this notification type
    final shouldSend = await shouldSendNotification(userId, type);
    if (!shouldSend) {
      print('إشعارات من نوع $type معطلة للمستخدم $userId');
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: userId,
        title: title,
        body: body,
        type: type,
        senderId: senderId,
        senderName: senderName,
        actionData: actionData,
        actionUserId: actionUserId
      );
      return;
    }
    
    try {
      // Get the user's FCM token
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final fcmToken = userDoc.data()?['fcmToken'];
      
      if (fcmToken == null) {
        print('لم يتم العثور على رمز FCM للمستخدم $userId');
      }
      
      // Generate a unique notification ID
      final String notificationId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Store notification in Firestore for the recipient
      await _firestore.collection('notifications').add({
        'id': notificationId,
        'title': title,
        'body': body,
        'type': type,
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'recipientId': userId,
        'senderId': senderId,
        'senderName': senderName,
        'actionData': actionData,
        'actionUserId': actionUserId,
      });
      
      // Log notification sent
      print('تم إرسال إشعار للمستخدم $userId من نوع $type');
      
    } catch (e) {
      print('خطأ في إرسال الإشعار: $e');
    }
  }

  // Notify followers about new post - UPDATED
  Future<void> notifyFollowersAboutNewPost(String postId, String postContent, {String? imageUrl}) async {
    try {
      // Get current user ID
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        print('Cannot send notifications: No current user');
        return;
      }

      // Get user information
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) {
        print('User document not found');
        return;
      }
      
      final userData = userDoc.data() as Map<String, dynamic>;
      final username = userData['username'] ?? 'مستخدم';
      
      // Create content preview
      final contentPreview = postContent.isEmpty 
          ? (imageUrl != null ? 'نشر صورة جديدة' : 'نشر منشورًا جديدًا')
          : (postContent.length > 50 ? postContent.substring(0, 47) + '...' : postContent);

      print('Searching for followers...');
      
      // Get followers from user document
      final List<dynamic> followers = userDoc.data()?['followers'] ?? [];
      
      if (followers.isEmpty) {
        print('No followers found in user document');
        
        // Try finding followers in the following collection as a backup
        final followingSnapshot = await _firestore
            .collection('following')
            .where('followedId', isEqualTo: userId)
            .get();
        
        if (followingSnapshot.docs.isEmpty) {
          print('No followers found in following collection either');
          return;
        }
        
        print('Processing ${followingSnapshot.docs.length} followers from following collection');
        
        // Process each follower and check notification preferences
        for (var doc in followingSnapshot.docs) {
          final followerId = doc.data()['followerId'];
          if (followerId == userId) continue; // Skip self
          
          // Check if follower has enabled this notification type
          final shouldSend = await shouldSendNotification(followerId, 'new_post');
          if (!shouldSend) {
            print('New post notifications are disabled for follower $followerId');
            
            // Store suppressed notification
            await _storeSuppressedNotification(
              userId: followerId,
              title: 'منشور جديد',
              body: '$username نشر منشورًا جديدًا: $contentPreview',
              type: 'new_post',
              senderId: userId,
              senderName: username,
              actionData: postId,
              actionUserId: userId,
              postId: postId,
              postTitle: contentPreview
            );
            continue;
          }
          
          try {
            // Create notification document directly
            await _firestore.collection('notifications').add({
              'id': '${DateTime.now().millisecondsSinceEpoch}_${followerId}_post',
              'title': 'منشور جديد',
              'body': '$username نشر منشورًا جديدًا: $contentPreview',
              'type': 'new_post',
              'isRead': false,
              'timestamp': FieldValue.serverTimestamp(),
              'createdAt': FieldValue.serverTimestamp(),
              'recipientId': followerId,
              'senderId': userId,
              'senderName': username,
              'senderProfileImage': userData['profileImageUrl'],
              'actionData': postId,
              'actionUserId': userId,
              'postId': postId
            });
            
            print('Created notification for follower: $followerId');
          } catch (e) {
            print('Error creating notification for follower $followerId: $e');
          }
        }
      } else {
        print('Processing ${followers.length} followers from user document');
        
        // Process followers directly from user document
        for (var followerId in followers) {
          if (followerId == userId) continue; // Skip self
          
          // Check if follower has enabled this notification type
          final shouldSend = await shouldSendNotification(followerId, 'new_post');
          if (!shouldSend) {
            print('New post notifications are disabled for follower $followerId');
            
            // Store suppressed notification
            await _storeSuppressedNotification(
              userId: followerId,
              title: 'منشور جديد',
              body: '$username نشر منشورًا جديدًا: $contentPreview',
              type: 'new_post',
              senderId: userId,
              senderName: username,
              actionData: postId,
              actionUserId: userId,
              postId: postId,
              postTitle: contentPreview
            );
            continue;
          }
          
          try {
            // Create notification document directly
            await _firestore.collection('notifications').add({
              'id': '${DateTime.now().millisecondsSinceEpoch}_${followerId}_post',
              'title': 'منشور جديد',
              'body': '$username نشر منشورًا جديدًا: $contentPreview',
              'type': 'new_post',
              'isRead': false,
              'timestamp': FieldValue.serverTimestamp(),
              'createdAt': FieldValue.serverTimestamp(),
              'recipientId': followerId,
              'senderId': userId,
              'senderName': username,
              'senderProfileImage': userData['profileImageUrl'],
              'actionData': postId,
              'actionUserId': userId,
              'postId': postId
            });
            
            print('Created notification for follower: $followerId');
          } catch (e) {
            print('Error creating notification for follower $followerId: $e');
          }
        }
      }
      
      print('Notification process completed');
    } catch (e) {
      print('Error in notifyFollowersAboutNewPost: $e');
    }
  }

  // Start listening to unread notification count changes
  void _startListeningToUnreadCount() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      _unreadNotificationsSubject.add(0);
      return;
    }
    
    // Listen to the notifications collection
    _firestore
        .collection('notifications')
        .where('recipientId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          final count = snapshot.docs.length;
          _unreadNotificationsSubject.add(count);
          _updateAppBadgeCount(count: count);
          print('تم تحديث عدد الإشعارات غير المقروءة: $count');
        }, onError: (error) {
          print('خطأ في الحصول على عدد الإشعارات غير المقروءة: $error');
          _unreadNotificationsSubject.add(0);
        });
  }

  // Update app badge count on iOS and some Android devices
  Future<void> _updateAppBadgeCount({int? count}) async {
    try {
      int badgeCount = count ?? currentUnreadCount;
      
      if (Platform.isIOS || await FlutterAppBadger.isAppBadgeSupported()) {
        await FlutterAppBadger.updateBadgeCount(badgeCount);
      }
      
      print('تم تحديث عدد شارة التطبيق إلى $badgeCount');
    } catch (e) {
      print('خطأ في تحديث عدد شارة التطبيق: $e');
    }
  }

  // Handle notification response
  void _handleNotificationResponse(NotificationResponse response) {
    // Parse the payload and navigate accordingly
    if (response.payload != null) {
      try {
        final data = json.decode(response.payload!);
        
        // Mark notification as read if we have an ID
        if (data['notificationId'] != null) {
          _markNotificationAsRead(data['notificationId']);
        }
        
        // Handle deep link navigation
        DeepLinkService.handleDeepLink(response.payload);
        
        print("تم النقر على الإشعار بالبيانات: $data");
      } catch (e) {
        print("خطأ في تحليل بيانات الإشعار: $e");
      }
    }
  }

  // Mark notification as read
  Future<void> _markNotificationAsRead(String notificationId) async {
    try {
      // Find the notification document
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('id', isEqualTo: notificationId)
          .get();
          
      // Update the document if found
      if (querySnapshot.docs.isNotEmpty) {
        await querySnapshot.docs.first.reference.update({'isRead': true});
        // The listener will update the badge count
      }
    } catch (e) {
      print("خطأ في تحديد الإشعار كمقروء: $e");
    }
  }

  // Save FCM token to Firestore
  Future<void> _saveTokenToFirestore(String token) async {
    final userId = _auth.currentUser?.uid;
    if (userId != null) {
      await _firestore.collection('users').doc(userId).update({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      }).catchError((error) {
        // If document doesn't exist, create it
        if (error.code == 'not-found') {
          return _firestore.collection('users').doc(userId).set({
            'fcmToken': token,
            'lastTokenUpdate': FieldValue.serverTimestamp(),
            'userId': userId,
          });
        }
        throw error;
      });
    }
  }

  // Handle foreground messages
  void _handleForegroundMessage(RemoteMessage message) {
    print("تم استلام رسالة في المقدمة: ${message.notification?.title}");
    
    // Check if this notification is for the current user
    final String? recipientId = message.data['recipientId'];
    final currentUserId = _auth.currentUser?.uid;
    
    // Only process if intended for current user
    if (recipientId == currentUserId) {
      // Show local notification
      _showLocalNotification(message);
      
      // Store notification in Firestore
      _storeNotificationInFirestore(message);
    }
  }

  // Handle background messages
  void _handleBackgroundMessage(RemoteMessage message) {
    print("تم استلام رسالة في الخلفية: ${message.notification?.title}");
    
    // Check if this notification is for the current user
    final String? recipientId = message.data['recipientId'];
    final currentUserId = _auth.currentUser?.uid;
    
    // Only process if intended for current user
    if (recipientId == currentUserId) {
      // Store notification in Firestore
      _storeNotificationInFirestore(message);
    }
  }

  // Store notification in Firestore
  Future<void> _storeNotificationInFirestore(RemoteMessage message) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId != null) {
        // Check if this notification is intended for this user
        final String? recipientId = message.data['recipientId'];
        if (recipientId == null || recipientId != userId) {
          // Skip if this notification is not explicitly for this user
          return;
        }
        
        // Check notification preferences
        final String notificationType = message.data['type'] ?? 'general';
        final shouldProcess = await shouldSendNotification(userId, notificationType);
        if (!shouldProcess) {
          print('Notification type $notificationType is disabled for user $userId - not storing');
          
          // Store as suppressed but marked as read
          await _storeSuppressedNotification(
            userId: userId,
            title: message.notification?.title ?? 'إشعار جديد',
            body: message.notification?.body ?? '',
            type: notificationType,
            senderId: message.data['senderId'],
            senderName: message.data['senderName'],
            actionData: message.data['actionData'],
            actionUserId: message.data['actionUserId']
          );
          return;
        }
        
        // Generate a unique notification ID
        final String notificationId = DateTime.now().millisecondsSinceEpoch.toString();
        
        // Add to notifications collection
        await _firestore.collection('notifications').add({
          'id': notificationId,
          'title': message.notification?.title ?? 'إشعار جديد',
          'body': message.notification?.body ?? '',
          'type': notificationType,
          'data': message.data,
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
          'recipientId': userId, // Explicitly set recipient ID
          'senderId': message.data['senderId'],
          'senderName': message.data['senderName'],
          'actionData': message.data['actionData'],
          'actionUserId': message.data['actionUserId'],
        });
      }
    } catch (e) {
      print("خطأ في تخزين الإشعار: $e");
    }
  }

  // Show local notification
  Future<void> _showLocalNotification(RemoteMessage message) async {
    final String? recipientId = message.data['recipientId'];
    final currentUserId = _auth.currentUser?.uid;
    
    // Skip if not intended for this user
    if (recipientId != currentUserId) return;
    
    // Check notification preferences
    final String notificationType = message.data['type'] ?? 'general';
    final shouldShow = await shouldSendNotification(currentUserId!, notificationType);
    if (!shouldShow) {
      print('Notification type $notificationType is disabled for user $currentUserId - not showing');
      return;
    }
    
    final androidPlatformChannelSpecifics = AndroidNotificationDetails(
      'green_land_channel',
      'إشعارات جرين لاند',
      channelDescription: 'إشعارات من تطبيق جرين لاند',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      sound: const RawResourceAndroidNotificationSound('notification_sound'),
    );
    
    final iOSPlatformChannelSpecifics = DarwinNotificationDetails();
    
    final platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );
    
    // Add notification ID to payload for tracking
    final Map<String, dynamic> payloadData = Map<String, dynamic>.from(message.data);
    final String notificationId = DateTime.now().millisecondsSinceEpoch.toString();
    payloadData['notificationId'] = notificationId;
    
    await _flutterLocalNotificationsPlugin.show(
      message.hashCode,
      message.notification?.title ?? 'إشعار جديد',
      message.notification?.body ?? '',
      platformChannelSpecifics,
      payload: json.encode(payloadData),
    );
  }

  // Handle notification when app is in background or terminated
  Future<void> setupInteractedMessage() async {
    // Get any messages which caused the application to open from a terminated state
    RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleMessage(initialMessage);
    }
    
    // Also handle any interaction when the app is in the background via a Stream listener
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  }

  // Handle notification message
  void _handleMessage(RemoteMessage message) {
    // Check if this notification is for the current user
    final String? recipientId = message.data['recipientId'];
    final currentUserId = _auth.currentUser?.uid;
    
    // Only process if it specifically matches current user
    if (recipientId == currentUserId) {
      // Mark notification as read since user opened it
      if (message.data['notificationId'] != null) {
        _markNotificationAsRead(message.data['notificationId']);
      }
      
      // Handle navigation based on notification type
      if (message.data['type'] == 'consultation') {
        // Navigate to consultation screen
        final consultationId = message.data['consultationId'];
        if (consultationId != null) {
          DeepLinkService.handleDeepLink('consultation/$consultationId');
        }
      }
    }
  }

  // Configure Android notification channel
  Future<void> _configureAndroidChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'green_land_channel',
      'إشعارات جرين لاند',
      description: 'تستخدم هذه القناة للإشعارات المهمة.',
      importance: Importance.high,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('notification_sound'),
    );
    
    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  // Show notification with tracking
  Future<void> showNotification(String title, String body, String payload, {String type = 'عام'}) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    // Parse payload to check data
    final Map<String, dynamic> payloadData = json.decode(payload);
    
    // Check if this notification is intended for current user
    final String? recipientId = payloadData['recipientId'];
    if (recipientId != null && recipientId != userId) {
      print('تخطي الإشعار: غير مخصص للمستخدم الحالي');
      return;
    }
    
    // Check notification preferences
    final shouldShow = await shouldSendNotification(userId, type);
    if (!shouldShow) {
      print('Notification type $type is disabled for user $userId - not showing');
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: userId,
        title: title,
        body: body,
        type: type,
        senderId: payloadData['senderId'],
        senderName: payloadData['senderName'],
        actionData: payloadData['actionData'],
        actionUserId: payloadData['actionUserId']
      );
      return;
    }
    
    // Generate a unique ID for this notification
    final notificationId = DateTime.now().millisecondsSinceEpoch.toString();
    
    // Track that notification was received
    await NotificationAnalytics.trackReceived(notificationId, type);
    
    // Add the notificationId to the payload
    payloadData['notificationId'] = notificationId;
    payloadData['type'] = type;
    payloadData['recipientId'] = userId; // Ensure recipientId is set correctly
    
    final androidPlatformChannelSpecifics = AndroidNotificationDetails(
      'green_land_channel',
      'إشعارات جرين لاند',
      channelDescription: 'تستخدم هذه القناة للإشعارات المهمة.',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      sound: const RawResourceAndroidNotificationSound('notification_sound'),
    );
    
    final iOSPlatformChannelSpecifics = DarwinNotificationDetails();
    
    final platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );
    
    await _flutterLocalNotificationsPlugin.show(
      notificationId.hashCode,
      title,
      body,
      platformChannelSpecifics,
      payload: json.encode(payloadData),
    );
    
    // Also store the notification in Firestore
    _storeNotificationDirectly(notificationId, title, body, type, payloadData);
  }

  // Store notification directly in Firestore
  Future<void> _storeNotificationDirectly(
    String notificationId,
    String title,
    String body,
    String type,
    Map<String, dynamic> data
  ) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    // Verify this notification is for the current user
    final String? recipientId = data['recipientId'];
    if (recipientId != null && recipientId != userId) {
      print('تخطي تخزين الإشعار: غير مخصص للمستخدم الحالي');
      return;
    }
    
    // Check notification preferences
    final shouldStore = await shouldSendNotification(userId, type);
    if (!shouldStore) {
      print('Notification type $type is disabled for user $userId - not storing');
      
      // Store as suppressed but don't notify
      await _storeSuppressedNotification(
        userId: userId,
        title: title,
        body: body,
        type: type,
        senderId: data['senderId'],
        senderName: data['senderName'],
        actionData: data['actionData'],
        actionUserId: data['actionUserId']
      );
      return;
    }
    
    try {
      await _firestore.collection('notifications').add({
        'id': notificationId,
        'title': title,
        'body': body,
        'type': type,
        'data': data,
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'recipientId': userId, // Ensure this is explicitly set
        'senderId': data['senderId'],
        'senderName': data['senderName'],
        'actionData': data['actionData'],
        'actionUserId': data['actionUserId'],
      });
    } catch (e) {
      print('خطأ في تخزين الإشعار مباشرة: $e');
    }
  }
  
  // Mark all notifications as read for the current user
  Future<void> markAllNotificationsAsRead() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      // Get all unread notifications for current user
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .where('recipientId', isEqualTo: userId)
          .get();
      
      // Create a batch to update all at once
      final batch = _firestore.batch();
      
      // Add each document to the batch update
      for (var doc in querySnapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      
      // Commit the batch
      await batch.commit();
      
      // Update app badge
      await _updateAppBadgeCount(count: 0);
      
      print('تم تحديد جميع الإشعارات كمقروءة للمستخدم $userId');
    } catch (e) {
      print('خطأ في تحديد جميع الإشعارات كمقروءة: $e');
    }
  }
  
  // Get all notifications for the current user
  Stream<List<DocumentSnapshot>> getNotifications() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      // Return empty list stream if no user is logged in
      return Stream.value([]);
    }
    
    return _firestore
        .collection('notifications')
        .where('recipientId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  // Mark notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      // Find the notification document
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('id', isEqualTo: notificationId)
          .where('recipientId', isEqualTo: userId)
          .get();
          
      // Update the document if found
      if (querySnapshot.docs.isNotEmpty) {
        await querySnapshot.docs.first.reference.update({'isRead': true});
      }
    } catch (e) {
      print("خطأ في تحديد الإشعار كمقروء: $e");
    }
  }
  
  // Delete a notification
  Future<void> deleteNotification(String notificationId) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      // Find the notification document
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('id', isEqualTo: notificationId)
          .where('recipientId', isEqualTo: userId)
          .get();
      
      // Delete the document if found
      if (querySnapshot.docs.isNotEmpty) {
        await querySnapshot.docs.first.reference.delete();
        print('تم حذف الإشعار $notificationId');
      }
    } catch (e) {
      print('خطأ في حذف الإشعار: $e');
    }
  }
  
  // Delete all notifications for the current user
  Future<void> deleteAllNotifications() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      // Get all notifications for this user
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .get();
      
      // Create a batch to delete all at once
      final batch = _firestore.batch();
      for (var doc in querySnapshot.docs) {
        batch.delete(doc.reference);
      }
      
      // Commit the batch
      await batch.commit();
      print('تم حذف جميع الإشعارات للمستخدم $userId');
    } catch (e) {
      print('خطأ في حذف جميع الإشعارات: $e');
      throw e; // Rethrow to handle in UI
    }
  }
  
  // Refresh the unread notification count manually
  Future<void> refreshUnreadCount() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      _unreadNotificationsSubject.add(0);
      return;
    }
    
    try {
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .where('recipientId', isEqualTo: userId)
          .get();
          
      final count = querySnapshot.docs.length;
      _unreadNotificationsSubject.add(count);
      await _updateAppBadgeCount(count: count);
    } catch (e) {
      print('خطأ في تحديث عدد الإشعارات غير المقروءة: $e');
    }
  }
  
  // Debug notification settings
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
  
  // Call this when auth state changes (login/logout)
  void handleAuthStateChanged(User? user) {
    if (user != null) {
      // User signed in, start listening to their notifications
      _startListeningToUnreadCount();
    } else {
      // User signed out, reset count
      _unreadNotificationsSubject.add(0);
      _updateAppBadgeCount(count: 0);
    }
  }
  
  // Dispose resources when no longer needed
  void dispose() {
    _unreadNotificationsSubject.close();
  }
}