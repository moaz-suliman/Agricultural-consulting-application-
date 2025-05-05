import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationAnalytics {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Track when a notification is received
  static Future<void> trackReceived(String notificationId, String type) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      await _firestore.collection('analytics').doc('notifications').collection('events').add({
        'userId': userId,
        'notificationId': notificationId,
        'type': type,
        'action': 'received',
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error tracking notification received: $e');
    }
  }

  // Track when a notification is opened
  static Future<void> trackOpened(String notificationId, String type) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      await _firestore.collection('analytics').doc('notifications').collection('events').add({
        'userId': userId,
        'notificationId': notificationId,
        'type': type,
        'action': 'opened',
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error tracking notification opened: $e');
    }
  }

  // Track when a notification is dismissed
  static Future<void> trackDismissed(String notificationId, String type) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      await _firestore.collection('analytics').doc('notifications').collection('events').add({
        'userId': userId,
        'notificationId': notificationId,
        'type': type,
        'action': 'dismissed',
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error tracking notification dismissed: $e');
    }
  }

  // Get notification engagement metrics
  static Future<Map<String, dynamic>> getEngagementMetrics() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return {};

      // Get all notification events for this user in the last 30 days
      final thirtyDaysAgo = DateTime.now().subtract(Duration(days: 30));
      final eventsSnapshot = await _firestore
          .collection('analytics')
          .doc('notifications')
          .collection('events')
          .where('userId', isEqualTo: userId)
          .where('timestamp', isGreaterThan: thirtyDaysAgo)
          .get();

      // Count events by type and action
      int totalReceived = 0;
      int totalOpened = 0;
      int totalDismissed = 0;
      
      Map<String, int> receivedByType = {};
      Map<String, int> openedByType = {};
      
      for (var doc in eventsSnapshot.docs) {
        final data = doc.data();
        final action = data['action'];
        final type = data['type'];
        
        if (action == 'received') {
          totalReceived++;
          receivedByType[type] = (receivedByType[type] ?? 0) + 1;
        } else if (action == 'opened') {
          totalOpened++;
          openedByType[type] = (openedByType[type] ?? 0) + 1;
        } else if (action == 'dismissed') {
          totalDismissed++;
        }
      }
      
      // Calculate open rates by type
      Map<String, double> openRateByType = {};
      receivedByType.forEach((type, received) {
        final opened = openedByType[type] ?? 0;
        if (received > 0) {
          openRateByType[type] = opened / received;
        } else {
          openRateByType[type] = 0.0;
        }
      });
      
      // Overall open rate
      double overallOpenRate = totalReceived > 0 ? totalOpened / totalReceived : 0.0;
      
      return {
        'totalReceived': totalReceived,
        'totalOpened': totalOpened,
        'totalDismissed': totalDismissed,
        'overallOpenRate': overallOpenRate,
        'openRateByType': openRateByType,
      };
    } catch (e) {
      print('Error getting notification metrics: $e');
      return {};
    }
  }
}
