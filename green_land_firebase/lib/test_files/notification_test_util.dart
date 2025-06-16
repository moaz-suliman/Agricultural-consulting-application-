import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationTestUtil {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Create a test notification for the current user
  static Future<void> createTestNotification({
    required String type,
    required String title,
    required String body,
  }) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        print('No user logged in');
        return;
      }

      await _firestore.collection('users').doc(userId).collection('notifications').add({
        'type': type,
        'title': title,
        'body': body,
        'senderId': 'test_sender',
        'senderName': 'Test Sender',
        'recipientId': userId,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      // Increment unread notifications counter
      await _firestore.collection('users').doc(userId).update({
        'unreadNotifications': FieldValue.increment(1),
      });

      print('Test notification created successfully');
    } catch (e) {
      print('Error creating test notification: $e');
    }
  }
}
