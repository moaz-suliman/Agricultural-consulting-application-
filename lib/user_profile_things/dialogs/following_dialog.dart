import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';


class FollowingDialog extends StatelessWidget {
  final String userId;

  const FollowingDialog({
    Key? key,
    required this.userId,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final FirebaseFirestore _firestore = FirebaseFirestore.instance;
    final FirebaseAuth _auth = FirebaseAuth.instance;
    
    return StreamBuilder<DocumentSnapshot>(
      stream: _firestore.collection('users').doc(userId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return AlertDialog(
            title: Text('يتابع'),
            content: Container(
              width: double.maxFinite,
              height: 300,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        
        final userData = snapshot.data!.data() as Map<String, dynamic>?;
        List<dynamic> followingIds = [];
        
        if (userData != null && userData.containsKey('following')) {
          if (userData['following'] is List) {
            followingIds = userData['following'];
          }
        }
        
        return AlertDialog(
          title: Center(
            child: Text(
              'يتابع',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          content: Container(
            width: double.maxFinite,
            height: 400,
            child: followingIds.isEmpty
              ? Center(child: Text('لا يتابع أحد'))
              : ListView.builder(
                  itemCount: followingIds.length,
                  itemBuilder: (context, index) {
                    final followingId = followingIds[index];
                    return StreamBuilder<DocumentSnapshot>(
                      stream: _firestore.collection('users').doc(followingId).snapshots(),
                      builder: (context, userSnapshot) {
                        if (!userSnapshot.hasData) {
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.grey[300],
                              child: Icon(Icons.person, color: Colors.white),
                            ),
                            title: Text('Loading...'),
                          );
                        }
                        
                        final followingData = userSnapshot.data!.data() as Map<String, dynamic>?;
                        if (followingData == null) {
                          return SizedBox.shrink();
                        }
                        
                        final username = followingData['username'] ?? 'User';
                        final profileImageUrl = followingData['profileImageUrl'];
                        
                        return ListTile(
                          leading: UserAvatar(
                            imageUrl: profileImageUrl,
                            username: username,
                            size: 40,
                            backgroundColor: Theme.of(context).primaryColor.withOpacity(0.2),
                          ),
                          title: Text(username),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.pushNamed(
                              context,
                              '/profile',
                              arguments: {
                                'userId': followingId,
                                'isCurrentUser': followingId == _auth.currentUser?.uid,
                                'initialPostId': null,
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('إغلاق'),
            ),
          ],
        );
      },
    );
  }
}