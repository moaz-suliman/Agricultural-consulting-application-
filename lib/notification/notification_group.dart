import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationGroup {
  final String id;
  final String title;
  final List<dynamic> notifications;
  final DateTime timestamp;
  final bool hasUnread;

  NotificationGroup({
    required this.id,
    required this.title,
    required this.notifications,
    required this.timestamp,
    required this.hasUnread,
  });

  factory NotificationGroup.fromMap(Map<String, dynamic> map, String id) {
    return NotificationGroup(
      id: id,
      title: map['title'] ?? 'الإشعارات',
      notifications: map['notifications'] ?? [],
      timestamp: (map['timestamp'] as dynamic)?.toDate() ?? DateTime.now(),
      hasUnread: map['hasUnread'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'notifications': notifications,
      'timestamp': timestamp,
      'hasUnread': hasUnread,
    };
  }
}