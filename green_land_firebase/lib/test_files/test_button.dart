import 'package:flutter/material.dart';
import 'package:green_land_firebase/test_files/notification_test_util.dart';

class NotificationTestButton extends StatelessWidget {
  const NotificationTestButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(16.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notification Testing',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16),
            Text(
              'Create test notifications to verify your notification system is working correctly.',
              style: TextStyle(
                color: Colors.grey[700],
              ),
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  icon: Icon(Icons.message),
                  label: Text('Message'),
                  onPressed: () {
                    NotificationTestUtil.createTestNotification(
                      type: 'message',
                      title: 'New Message',
                      body: 'You have received a new message from a user',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Test message notification created')),
                    );
                  },
                ),
                ElevatedButton.icon(
                  icon: Icon(Icons.favorite),
                  label: Text('Like'),
                  onPressed: () {
                    NotificationTestUtil.createTestNotification(
                      type: 'like',
                      title: 'New Like',
                      body: 'Someone liked your post',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Test like notification created')),
                    );
                  },
                ),
                ElevatedButton.icon(
                  icon: Icon(Icons.comment),
                  label: Text('Comment'),
                  onPressed: () {
                    NotificationTestUtil.createTestNotification(
                      type: 'comment',
                      title: 'New Comment',
                      body: 'Someone commented on your post',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Test comment notification created')),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
