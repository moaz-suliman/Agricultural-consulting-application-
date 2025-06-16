import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/models/notification_model.dart';
import 'package:green_land_firebase/services/app_notification_service.dart'; // Changed import to app_notification_service

class NotificationProvider with ChangeNotifier {
  final AppNotificationService _notificationService = AppNotificationService(); // Changed to AppNotificationService
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  StreamSubscription? _notificationsSubscription;
  
  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  
  NotificationProvider() {
    _initStreams();
  }
  
  void _initStreams() {
    _isLoading = true;
    notifyListeners();
    
    final userId = _auth.currentUser?.uid;
    if (userId != null) {
      // Listen for notifications - Fixed collection path to match the one used in AppNotificationService
      _notificationsSubscription = _firestore
          .collection('notifications') // Using the 'notifications' collection instead of nested collection
          .where('recipientId', isEqualTo: userId)
          .orderBy('createdAt', descending: true) // Using 'createdAt' instead of 'timestamp'
          .snapshots()
          .listen(
        (snapshot) {
          _notifications = snapshot.docs
              .map((doc) {
                final data = doc.data();
                data['id'] = doc.id; // Add document ID to data
                
                // Handle timestamp conversion
                DateTime timestamp = DateTime.now();
                if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
                  timestamp = (data['createdAt'] as Timestamp).toDate();
                }
                
                return NotificationModel(
                  id: doc.id,
                  title: data['title'] ?? 'إشعار جديد',
                  body: data['body'] ?? '',
                  type: data['type'] ?? 'general',
                  timestamp: timestamp,
                  isRead: data['isRead'] ?? false,
                  senderId: data['senderId'],
                  senderName: data['senderName'],
                  actionData: data['actionData'] ?? data['postId'], // For backward compatibility
                  recipientId: data['recipientId'] ?? userId,
                  // Add additional fields if needed
                  postId: data['postId'],
                  postTitle: data['postTitle'],
                  commentId: data['commentId'],
                  commentContent: data['commentContent'] ?? data['comment'],
                  rating: data['rating'],
                );
              })
              .toList();
          
          // Count unread notifications
          _unreadCount = _notifications.where((n) => !n.isRead).length;
          
          _isLoading = false;
          notifyListeners();
        },
        onError: (error) {
          print('خطأ في جلب الإشعارات: $error');
          _isLoading = false;
          notifyListeners();
        },
      );
    } else {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> markAsRead(String notificationId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId != null) {
        // Use the notification service to mark as read
        await _notificationService.markNotificationAsRead(notificationId);
        
        // Update local state
        final index = _notifications.indexWhere((n) => n.id == notificationId);
        if (index != -1) {
          _notifications[index] = NotificationModel(
            id: _notifications[index].id,
            title: _notifications[index].title,
            body: _notifications[index].body,
            type: _notifications[index].type,
            timestamp: _notifications[index].timestamp,
            isRead: true,
            senderId: _notifications[index].senderId,
            senderName: _notifications[index].senderName,
            actionData: _notifications[index].actionData,
            recipientId: _notifications[index].recipientId,
            postId: _notifications[index].postId,
            postTitle: _notifications[index].postTitle,
            commentId: _notifications[index].commentId,
            commentContent: _notifications[index].commentContent,
            rating: _notifications[index].rating,
          );
          
          if (_unreadCount > 0) _unreadCount--;
          notifyListeners();
        }
      }
    } catch (e) {
      print('خطأ في تحديث حالة قراءة الإشعار: $e');
    }
  }
  
  Future<void> markAllAsRead() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId != null) {
        // Use the notification service to mark all as read
        await _notificationService.markAllNotificationsAsRead();
        
        // Update local state
        for (int i = 0; i < _notifications.length; i++) {
          _notifications[i] = NotificationModel(
            id: _notifications[i].id,
            title: _notifications[i].title,
            body: _notifications[i].body,
            type: _notifications[i].type,
            timestamp: _notifications[i].timestamp,
            isRead: true,
            senderId: _notifications[i].senderId,
            senderName: _notifications[i].senderName,
            actionData: _notifications[i].actionData,
            recipientId: _notifications[i].recipientId,
            postId: _notifications[i].postId,
            postTitle: _notifications[i].postTitle,
            commentId: _notifications[i].commentId,
            commentContent: _notifications[i].commentContent,
            rating: _notifications[i].rating,
          );
        }
        
        _unreadCount = 0;
        notifyListeners();
      }
    } catch (e) {
      print('خطأ في تحديث حالة قراءة جميع الإشعارات: $e');
    }
  }
  
  Future<void> deleteNotification(String notificationId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId != null) {
        // Check if notification is unread before deleting
        final index = _notifications.indexWhere((n) => n.id == notificationId);
        final isUnread = index != -1 ? !_notifications[index].isRead : false;
        
        // Use the notification service to delete
        await _notificationService.deleteNotification(notificationId);
        
        // Update local state
        if (index != -1) {
          _notifications.removeAt(index);
          if (isUnread && _unreadCount > 0) _unreadCount--;
          notifyListeners();
        }
      }
    } catch (e) {
      print('خطأ في حذف الإشعار: $e');
    }
  }
  
  Future<void> refreshNotifications() async {
    _initStreams();
  }
  
  @override
  void dispose() {
    _notificationsSubscription?.cancel();
    super.dispose();
  }
}