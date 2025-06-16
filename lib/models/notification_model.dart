// Add this to your notification_model.dart file
// This ensures compatibility with your AppNotificationService

import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime timestamp;
  final bool isRead;
  final String? senderId;
  final String? senderName;
  final String? actionData;
  final String recipientId;
  final String? postId;
  final String? postTitle;
  final String? commentId;
  final String? commentContent;
  final int? rating;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.timestamp,
    required this.isRead,
    this.senderId,
    this.senderName,
    this.actionData,
    required this.recipientId,
    this.postId,
    this.postTitle,
    this.commentId,
    this.commentContent,
    this.rating,
  });

  // Factory method to create from Firestore document
  factory NotificationModel.fromFirestore(Map<String, dynamic> data, String id) {
    // Handle timestamp (can be null or not a Timestamp)
    DateTime timestamp = DateTime.now();
    if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
      timestamp = (data['createdAt'] as Timestamp).toDate();
    }
    
    return NotificationModel(
      id: id,
      title: data['title'] ?? 'إشعار جديد',
      body: data['body'] ?? '',
      type: data['type'] ?? 'general',
      timestamp: timestamp,
      isRead: data['isRead'] ?? false,
      senderId: data['senderId'],
      senderName: data['senderName'],
      actionData: data['actionData'] ?? data['postId'], // For backwards compatibility
      recipientId: data['recipientId'] ?? '',
      postId: data['postId'],
      postTitle: data['postTitle'],
      commentId: data['commentId'],
      commentContent: data['commentContent'] ?? data['comment'], // For backwards compatibility
      rating: data['rating'],
    );
  }

  // Convert to map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'body': body,
      'type': type,
      'timestamp': timestamp,
      'isRead': isRead,
      'senderId': senderId,
      'senderName': senderName,
      'actionData': actionData,
      'recipientId': recipientId,
      'postId': postId,
      'postTitle': postTitle,
      'commentId': commentId,
      'commentContent': commentContent,
      'rating': rating,
    };
  }
}