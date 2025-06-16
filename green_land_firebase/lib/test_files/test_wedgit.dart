import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Standalone notification test widget - paste this anywhere in your app
class NotificationTester extends StatefulWidget {
  const NotificationTester({Key? key}) : super(key: key);

  @override
  State<NotificationTester> createState() => _NotificationTesterState();
}

class _NotificationTesterState extends State<NotificationTester> {
  int _unreadCount = 0;
  bool _loading = true;
  String _userId = "";
  String _error = "";

  @override
  void initState() {
    super.initState();
    _checkCurrentUser();
  }

  void _checkCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loading = false;
        _error = "Not logged in";
      });
      return;
    }
    
    setState(() {
      _userId = user.uid;
    });
    
    _loadNotificationCount();
    _setupListener();
  }
  
  Future<void> _loadNotificationCount() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _userId)
          .where('isRead', isEqualTo: false)
          .get();
      
      setState(() {
        _unreadCount = snapshot.docs.length;
        _loading = false;
      });
      
      print("Direct query found ${snapshot.docs.length} unread notifications");
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString();
      });
      print("Error in direct query: $e");
    }
  }
  
  void _setupListener() {
    FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: _userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen(
          (snapshot) {
            print("Stream update: ${snapshot.docs.length} unread notifications");
            setState(() {
              _unreadCount = snapshot.docs.length;
            });
          },
          onError: (e) {
            print("Stream error: $e");
            setState(() {
              _error = "Stream error: $e";
            });
          }
        );
  }
  
  Future<void> _createTestNotification() async {
    try {
      setState(() {
        _loading = true;
      });
      
      final doc = await FirebaseFirestore.instance.collection('notifications').add({
        'recipientId': _userId,
        'senderId': 'test',
        'senderName': 'Test Sender',
        'type': 'test',
        'actionData': '',
        'postTitle': 'Test Notification',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'title': 'Test Notification',
        'body': 'This is a test notification',
      });
      
      print("Created test notification with ID: ${doc.id}");
      
      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = "Create error: $e";
      });
      print("Error creating notification: $e");
    }
  }
  
  Future<void> _markAllAsRead() async {
    try {
      setState(() {
        _loading = true;
      });
      
      final batch = FirebaseFirestore.instance.batch();
      final docs = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _userId)
          .where('isRead', isEqualTo: false)
          .get();
      
      for (var doc in docs.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      
      await batch.commit();
      print("Marked ${docs.docs.length} notifications as read");
      
      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = "Update error: $e";
      });
      print("Error marking as read: $e");
    }
  }
  
  Future<void> _deleteAllNotifications() async {
    try {
      setState(() {
        _loading = true;
      });
      
      final batch = FirebaseFirestore.instance.batch();
      final docs = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _userId)
          .get();
      
      for (var doc in docs.docs) {
        batch.delete(doc.reference);
      }
      
      await batch.commit();
      print("Deleted ${docs.docs.length} notifications");
      
      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = "Delete error: $e";
      });
      print("Error deleting notifications: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Notification Tester',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_error.isNotEmpty)
              Text('Error: $_error', style: TextStyle(color: Colors.red))
            else
              ...[
                Text('User ID: $_userId'),
                const SizedBox(height: 8),
                
                // Notification count and badge
                Row(
                  children: [
                    const Text('Unread Notifications:'),
                    const SizedBox(width: 8),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.notifications, size: 30),
                        if (_unreadCount > 0)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Test actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton(
                      onPressed: _createTestNotification,
                      child: const Text('Create Test'),
                    ),
                    ElevatedButton(
                      onPressed: _markAllAsRead,
                      child: const Text('Mark All Read'),
                    ),
                    ElevatedButton(
                      onPressed: _deleteAllNotifications,
                      child: const Text('Delete All'),
                    ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}