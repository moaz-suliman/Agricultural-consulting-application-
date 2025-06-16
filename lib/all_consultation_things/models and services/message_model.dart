import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  String id;
  String consultationId;
  String senderId;
  String senderName;
  String content;
  String contentType;
  DateTime createdAt;
  bool isRead; // Added isRead field

  // Content type constants
  static const String TYPE_TEXT = 'text';
  static const String TYPE_IMAGE = 'image';

  MessageModel({
    required this.id,
    required this.consultationId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.contentType,
    required this.createdAt,
    this.isRead = false, // Default to unread
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] ?? '',
      consultationId: json['consultationId'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? '',
      content: json['content'] ?? '',
      contentType: json['contentType'] ?? TYPE_TEXT,
      createdAt: json['createdAt'] is Timestamp 
          ? (json['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      isRead: json['isRead'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'consultationId': consultationId,
      'senderId': senderId,
      'senderName': senderName,
      'content': content,
      'contentType': contentType,
      'createdAt': Timestamp.fromDate(createdAt),
      'isRead': isRead,
    };
  }
}