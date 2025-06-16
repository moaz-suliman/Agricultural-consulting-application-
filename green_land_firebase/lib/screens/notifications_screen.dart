import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/message_and_chat/chat_window.dart';
import 'package:green_land_firebase/notification/notification_group.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:intl/intl.dart';
import '../models/notification_model.dart';
import '../services/app_notification_service.dart';
import 'package:green_land_firebase/all_consultation_things/consultation_details_screen.dart';

class NotificationsScreen extends StatefulWidget {
  @override
  _NotificationsScreenState createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AppNotificationService _notificationService = AppNotificationService();
  
  late TabController _tabController;
  bool _isLoading = true;
  List<NotificationModel> _allNotifications = [];
  List<NotificationGroup> _notificationGroups = [];
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadNotifications();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      // Get all notifications from the main notifications collection
      final notificationsSnapshot = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();
      
      // Mark all notifications as read
      final batch = _firestore.batch();
      
      // Update each notification to be read
      for (var doc in notificationsSnapshot.docs) {
        if (doc.data()['isRead'] == false) {
          batch.update(doc.reference, {'isRead': true});
        }
      }
      
      // Commit the batch
      await batch.commit();
      
      // Call mark all notifications as read in the notification service
      await _notificationService.markAllNotificationsAsRead();
      
      // Convert to notification models
      _allNotifications = notificationsSnapshot.docs.map((doc) {
        final data = doc.data();
        // Make sure timestamp is properly handled
        final timestamp = data['createdAt'] is Timestamp 
            ? (data['createdAt'] as Timestamp).toDate() 
            : DateTime.now();
            
        return NotificationModel(
          id: doc.id,
          title: data['title'] ?? 'إشعار جديد',
          body: data['body'] ?? '',
          type: data['type'] ?? 'general',
          timestamp: timestamp,
          isRead: true, // Mark as read locally too
          senderId: data['senderId'],
          senderName: data['senderName'],
          actionData: data['actionData'] ?? data['postId'], // For backward compatibility
          recipientId: data['recipientId'] ?? userId,
          postId: data['postId'],
          postTitle: data['postTitle'],
          commentId: data['commentId'],
          commentContent: data['commentContent'] ?? data['comment'],
          rating: data['rating'] is int ? data['rating'] : null,
        );
      }).toList();
      
      // Group notifications by date
      _notificationGroups = _groupNotificationsByDate();
      
    } catch (e) {
      print('Error loading notifications: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل في تحميل الإشعارات')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  List<NotificationGroup> _groupNotificationsByDate() {
    // Group notifications by date
    Map<String, List<NotificationModel>> groupedByDate = {};
    
    for (var notification in _allNotifications) {
      final date = DateFormat('yyyy-MM-dd').format(notification.timestamp);
      if (!groupedByDate.containsKey(date)) {
        groupedByDate[date] = [];
      }
      groupedByDate[date]!.add(notification);
    }
    
    // Convert to notification groups
    List<NotificationGroup> groups = [];
    groupedByDate.forEach((date, notifications) {
      final timestamp = DateTime.parse(date);
      
      groups.add(NotificationGroup(
        id: date,
        title: _getDateTitle(timestamp),
        notifications: notifications,
        timestamp: timestamp,
        hasUnread: false, // All notifications are now read
      ));
    });
    
    // Sort by date (newest first)
    groups.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    
    return groups;
  }
  
  String _getDateTitle(DateTime date) {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return 'اليوم';
    } else if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) {
      return 'الأمس';
    } else {
      return DateFormat.yMMMd('ar').format(date);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    
    return Scaffold(
      appBar: AppBar(
        title: Text('الإشعارات'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'الكل'),
            Tab(text: 'حسب التاريخ'),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.delete_sweep),
            onPressed: _showClearDialog,
            tooltip: 'مسح الكل',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(primaryColor)))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAllNotificationsList(),
                _buildGroupedNotificationsList(),
              ],
            ),
    );
  }
  
  Widget _buildAllNotificationsList() {
    if (_allNotifications.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_off, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'لا يوجد إشعارات حتى الآن',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }
    
    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView.builder(
        itemCount: _allNotifications.length,
        itemBuilder: (context, index) {
          final notification = _allNotifications[index];
          return _buildNotificationTile(notification);
        },
      ),
    );
  }
  
  Widget _buildGroupedNotificationsList() {
    if (_notificationGroups.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_off, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'لا يوجد إشعارات حتى الآن',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }
    
    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView.builder(
        itemCount: _notificationGroups.length,
        itemBuilder: (context, index) {
          final group = _notificationGroups[index];
          return _buildNotificationGroup(group);
        },
      ),
    );
  }
  
  Widget _buildNotificationGroup(NotificationGroup group) {
    return ExpansionTile(
      title: Text(
        group.title,
        style: TextStyle(
          fontWeight: FontWeight.normal,
        ),
      ),
      subtitle: Text('${group.notifications.length} إشعار'),
      leading: CircleAvatar(
        backgroundColor: Colors.grey,
        child: Text(
          group.notifications.length.toString(),
          style: TextStyle(color: Colors.white),
        ),
      ),
      children: group.notifications.map((notification) {
        return _buildNotificationTile(notification as NotificationModel);
      }).toList(),
    );
  }
  
  Widget _buildNotificationTile(NotificationModel notification) {
    return Dismissible(
      key: Key(notification.id),
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete, color: Colors.white),
      ),
      direction: DismissDirection.endToStart,
      onDismissed: (direction) {
        _deleteNotification(notification.id);
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _getNotificationColor(notification.type),
          child: Icon(_getNotificationIcon(notification.type), color: Colors.white, size: 20),
        ),
        title: Text(
          notification.title,
          style: TextStyle(
            fontWeight: FontWeight.normal,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notification.body),
            SizedBox(height: 4),
            Text(
              _formatTimestamp(notification.timestamp),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        isThreeLine: true,
        onTap: () => _handleNotificationTap(notification),
      ),
    );
  }
  
  // Add navigation to chat
  void _navigateToChat(String chatId, String otherUserId) async {
    try {
      // Show loading indicator
      setState(() {
        _isLoading = true;
      });
      
      // Get the other user's information
      final otherUserDoc = await _firestore.collection('users').doc(otherUserId).get();
      
      if (!otherUserDoc.exists) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('المستخدم غير موجود')),
        );
        return;
      }
      
      final otherUserData = otherUserDoc.data()!;
      final otherUserName = otherUserData['username'] ?? 'مستخدم';
      
      setState(() {
        _isLoading = false;
      });
      
      // Navigate to the chat screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MessageWindow(
            chatId: chatId,
            otherUserId: otherUserId,
            username: otherUserName,
            userId: _auth.currentUser!.uid,
            otherUserName: otherUserName,
          ),
        ),
      );
    } catch (e) {
      print('Error navigating to chat: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل الانتقال إلى المحادثة: $e')),
      );
    }
  }
  
  void _handleNotificationTap(NotificationModel notification) {
    // Navigate based on notification type and action data
    try {
      switch (notification.type) {
        case 'chat_message':
        case 'chat_image':
        case 'chat_file':
          // Navigate to the chat if we have chatId and senderId
          if (notification.actionData != null && notification.senderId != null) {
            _navigateToChat(notification.actionData!, notification.senderId!);
          }
          break;
          
        case 'like':
        case 'comment':
        case 'rating':
        case 'new_post':
          // Navigate to the post if we have postId
          if (notification.postId != null || notification.actionData != null) {
            final postId = notification.postId ?? notification.actionData;
            _navigateToPost(postId!);
          }
          break;
          
        case 'follow':
          // Navigate to follower's profile
          if (notification.senderId != null) {
            _navigateToUserProfile(notification.senderId!);
          }
          break;
          
        case 'comment_like':
          // Navigate to the post with the comment
          if (notification.postId != null || notification.actionData != null) {
            final postId = notification.postId ?? notification.actionData;
            // Optionally pass commentId to scroll to specific comment
            _navigateToPost(postId!, notification.commentId);
          }
          break;

        // أنواع إشعارات الاستشارات
        case 'consultation':
        case 'consultation_status':
        case 'consultation_datetime':
        case 'consultation_message':
        case 'consultation_completed':
          // الانتقال إلى صفحة تفاصيل الاستشارة إذا كان لدينا معرف الاستشارة
          if (notification.actionData != null && notification.actionData!.isNotEmpty) {
            _navigateToConsultation(notification.actionData!);
          }
          break;
          
        default:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('نوع الإشعار غير مدعوم للتنقل')),
          );
          break;
      }
    } catch (e) {
      print('Error handling notification tap: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء معالجة الإشعار')),
      );
    }
  }
  
  // الانتقال إلى صفحة تفاصيل الاستشارة
  void _navigateToConsultation(String consultationId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultationDetailsScreen(
          consultationId: consultationId,
        ),
      ),
    );
  }
  
  // Navigate to post details
  void _navigateToPost(String postId, [String? commentId]) async {
    try {
      // Show loading indicator
      setState(() {
        _isLoading = true;
      });
      
      final userId = _auth.currentUser?.uid;
      
      // STEP 1: Get the post data
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      
      if (!postDoc.exists) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('المنشور غير موجود')),
        );
        return;
      }
      
      final postData = postDoc.data()!;
      
      // STEP 2: Get the user-specific data for this post
      // Check if user has liked this post
      bool isLiked = false;
      if (userId != null) {
        final userLikesDoc = await _firestore.collection('userLikes').doc(userId).get();
        if (userLikesDoc.exists) {
          final likedPosts = List<String>.from(userLikesDoc.data()?['likedPosts'] ?? []);
          isLiked = likedPosts.contains(postId);
        }
      }
      
      // Get user's rating for this post
      int? userRating;
      if (userId != null) {
        final userRatingDoc = await _firestore
            .collection('userRatings')
            .doc(userId)
            .collection('ratings')
            .doc(postId)
            .get();
        
        if (userRatingDoc.exists) {
          userRating = userRatingDoc.data()?['rating'];
        }
      }
      
      // STEP 3: Get the comments for this post
      final commentsSnapshot = await _firestore
          .collection('posts')
          .doc(postId)
          .collection('comments')
          .orderBy('createdAt', descending: false)
          .get();
      
      final comments = commentsSnapshot.docs.map((doc) {
        final data = doc.data();
        final comment = Comment.fromFirestore(data, doc.id);
        
        // Set isLiked based on current user
        final userId = FirebaseAuth.instance.currentUser?.uid;
        if (userId != null) {
          final likedUsers = List<String>.from(data['likedUsers'] ?? []);
          comment.isLiked = likedUsers.contains(userId);
        }
        
        return comment;
      }).toList();
      
      // Check if user has commented on this post
      bool hasUserCommented = false;
      if (userId != null) {
        hasUserCommented = comments.any((comment) => comment.userId == userId);
      }
      
      // STEP 4: Create the Post object
      final post = Post(
        id: postId,
        username: postData['username'] ?? '',
        content: postData['content'] ?? '',
        reactions: Map<String, int>.from(postData['reactions'] ?? {'like': 0}),
        comments: comments,
        rating: (postData['rating'] ?? 0).toDouble(),
        userType: postData['userType'] ?? 'user',
        userId: postData['userId'] ?? '',
        imageUrl: postData['imageUrl'] ?? '',
        isBold: postData['isBold'] ?? false,
        isItalic: postData['isItalic'] ?? false,
        userProfileImage: postData['userProfileImage'],
        createdAt: postData['createdAt'] != null ? (postData['createdAt'] as Timestamp).toDate() : DateTime.now(),
        commentCount: postData['commentCount'] ?? 0,
        ratingCount: postData['ratingCount'] ?? 0,
        userRating: userRating,
        hasUserCommented: hasUserCommented,
      );
      
      // STEP 5: Get following status
      bool isFollowing = false;
      if (userId != null && post.userId != userId) {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        if (userDoc.exists) {
          final following = List<String>.from(userDoc.data()?['following'] ?? []);
          isFollowing = following.contains(post.userId);
        }
      }
      
      setState(() {
        _isLoading = false;
      });
      
      // STEP 6: Navigate to detailed post page
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DetailedPostPage(
            post: post,
            isLiked: isLiked,
            isFollowing: isFollowing,
            onPostUpdated: () {
              // Refresh data when returning
              _loadNotifications();
            },
          ),
        ),
      );

    } catch (e) {
      print('Error navigating to post: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل الانتقال إلى المنشور: $e')),
      );
    }
  }
  
  // Navigate to user profile
  void _navigateToUserProfile(String userId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UserProfilePage(
          userId: userId,
          isCurrentUser: userId == _auth.currentUser?.uid,
          initialPostId: null,
        ),
      ),
    );
  }
  
  // Like post action
  void _likePost(Post post) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      // Get the user's liked posts document
      final userLikesRef = _firestore.collection('userLikes').doc(userId);
      final userLikesDoc = await userLikesRef.get();
      
      // Check if user has already liked this post
      List<String> likedPosts = [];
      if (userLikesDoc.exists) {
        likedPosts = List<String>.from(userLikesDoc.data()?['likedPosts'] ?? []);
      }
      
      // Toggle like status
      bool isLiked = likedPosts.contains(post.id);
      
      if (isLiked) {
        // Unlike the post
        likedPosts.remove(post.id);
        
        // Update the post's reaction count
        await _firestore.collection('posts').doc(post.id).update({
          'reactions.like': FieldValue.increment(-1)
        });
      } else {
        // Like the post
        likedPosts.add(post.id);
        
        // Update the post's reaction count
        await _firestore.collection('posts').doc(post.id).update({
          'reactions.like': FieldValue.increment(1)
        });
        
        // Send a notification to the post's author if it's not the current user
        if (post.userId != userId) {
          // Create notification
          await _firestore.collection('notifications').add({
            'type': 'like',
            'senderId': userId,
            'senderName': await _getCurrentUsername(),
            'recipientId': post.userId,
            'postId': post.id,
            'postTitle': post.content.length > 50 ? post.content.substring(0, 50) + '...' : post.content,
            'title': 'إعجاب جديد بمنشورك',
            'body': '${await _getCurrentUsername()} أعجب بمنشورك',
            'createdAt': FieldValue.serverTimestamp(),
            'isRead': false
          });
        }
      }
      
      // Update user's liked posts
      await userLikesRef.set({
        'likedPosts': likedPosts
      }, SetOptions(merge: true));
      
    } catch (e) {
      print('Error toggling like: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء الإعجاب بالمنشور')),
      );
    }
  }
  
  // Show comments action
  void _showCommentsAction(Post post) {
    // This will be handled by the DetailedPostPage
    // The navigation to post details already includes comments
  }
  
  // Open rating dialog
  void _openRatingDialog(Post post) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تقييم المنشور'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('اختر تقييمك لهذا المنشور:'),
            SizedBox(height: 16),
            // Star rating row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) => 
                IconButton(
                  icon: Icon(
                    post.userRating != null && post.userRating! > index 
                        ? Icons.star 
                        : Icons.star_border,
                    color: Colors.amber,
                    size: 30,
                  ),
                  onPressed: () => _submitRating(post, index + 1),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
        ],
      ),
    );
  }
  
  // Submit rating action
  void _submitRating(Post post, int rating) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      Navigator.pop(context); // Close the dialog
      
      // Get the user's previous rating if any
      final userRatingRef = _firestore
          .collection('userRatings')
          .doc(userId)
          .collection('ratings')
          .doc(post.id);
      
      final userRatingDoc = await userRatingRef.get();
      int? previousRating;
      
      if (userRatingDoc.exists) {
        previousRating = userRatingDoc.data()?['rating'];
      }
      
      // Update the user's rating
      await userRatingRef.set({
        'rating': rating,
        'updatedAt': FieldValue.serverTimestamp()
      });
      
      // Update the post's average rating
      final postRef = _firestore.collection('posts').doc(post.id);
      
      if (previousRating != null) {
        // User is updating their rating
        // Calculate the new sum of ratings and update
        final postDoc = await postRef.get();
        final currentRatingCount = postDoc.data()?['ratingCount'] ?? 0;
        final currentRating = postDoc.data()?['rating'] ?? 0.0;
        
        // Calculate the current sum of all ratings
        double ratingSum = currentRating * currentRatingCount;
        
        // Subtract the old rating and add the new one
        ratingSum = ratingSum - previousRating + rating;
        
        // Calculate the new average
        double newAverage = currentRatingCount > 0 ? ratingSum / currentRatingCount : 0.0;
        
        // Update the post
        await postRef.update({
          'rating': newAverage,
        });
      } else {
        // This is a new rating
        // Get current rating data
        final postDoc = await postRef.get();
        final currentRatingCount = postDoc.data()?['ratingCount'] ?? 0;
        final currentRating = postDoc.data()?['rating'] ?? 0.0;
        
        // Calculate the current sum of all ratings
        double ratingSum = currentRating * currentRatingCount;
        
        // Add the new rating
        ratingSum += rating;
        
        // Calculate the new average
        double newAverage = (currentRatingCount + 1) > 0 ? ratingSum / (currentRatingCount + 1) : 0.0;
        
        // Update the post
        await postRef.update({
          'rating': newAverage,
          'ratingCount': FieldValue.increment(1)
        });
        
        // Send a notification to the post's author if it's not the current user
        if (post.userId != userId) {
          // Create notification
          await _firestore.collection('notifications').add({
            'type': 'rating',
            'senderId': userId,
            'senderName': await _getCurrentUsername(),
            'recipientId': post.userId,
            'postId': post.id,
            'postTitle': post.content.length > 50 ? post.content.substring(0, 50) + '...' : post.content,
            'title': 'تقييم جديد لمنشورك',
            'body': '${await _getCurrentUsername()} قام بتقييم منشورك',
            'rating': rating,
            'createdAt': FieldValue.serverTimestamp(),
            'isRead': false
          });
        }
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ تقييمك بنجاح')),
      );
      
    } catch (e) {
      print('Error submitting rating: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تقييم المنشور')),
      );
    }
  }
  
  // Toggle follow user action
  void _toggleFollowUser(String targetUserId) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null || targetUserId == currentUserId) return;
      
      // Get current user's doc
      final userDoc = await _firestore.collection('users').doc(currentUserId).get();
      List<String> following = List<String>.from(userDoc.data()?['following'] ?? []);
      
      // Check if already following
      bool isFollowing = following.contains(targetUserId);
      
      if (isFollowing) {
        // Unfollow
        following.remove(targetUserId);
        
        // Update following and followers counts
        await _firestore.collection('users').doc(currentUserId).update({
          'following': following,
          'followingCount': FieldValue.increment(-1)
        });
        
        await _firestore.collection('users').doc(targetUserId).update({
          'followersCount': FieldValue.increment(-1)
        });
        
        // Also remove from followers list
        final targetUserDoc = await _firestore.collection('users').doc(targetUserId).get();
        List<String> followers = List<String>.from(targetUserDoc.data()?['followers'] ?? []);
        followers.remove(currentUserId);
        
        await _firestore.collection('users').doc(targetUserId).update({
          'followers': followers
        });
        
      } else {
        // Follow
        following.add(targetUserId);
        
        // Update following and followers counts
        await _firestore.collection('users').doc(currentUserId).update({
          'following': following,
          'followingCount': FieldValue.increment(1)
        });
        
        await _firestore.collection('users').doc(targetUserId).update({
          'followersCount': FieldValue.increment(1)
        });
        
        // Also add to followers list
        final targetUserDoc = await _firestore.collection('users').doc(targetUserId).get();
        List<String> followers = List<String>.from(targetUserDoc.data()?['followers'] ?? []);
        followers.add(currentUserId);
        
        await _firestore.collection('users').doc(targetUserId).update({
          'followers': followers
        });
        
        // Send a notification
        await _firestore.collection('notifications').add({
          'type': 'follow',
          'senderId': currentUserId,
          'senderName': await _getCurrentUsername(),
          'recipientId': targetUserId,
          'title': 'متابع جديد',
          'body': '${await _getCurrentUsername()} بدأ بمتابعتك',
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false
        });
      }
      
    } catch (e) {
      print('Error toggling follow: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تغيير حالة المتابعة')),
      );
    }
  }
  
  // Helper method to get current username
  Future<String> _getCurrentUsername() async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return '';
      
      final userDoc = await _firestore.collection('users').doc(currentUserId).get();
      return userDoc.data()?['username'] ?? '';
    } catch (e) {
      print('Error getting username: $e');
      return '';
    }
  }
  
  Future<void> _deleteNotification(String notificationId) async {
    try {
      await _notificationService.deleteNotification(notificationId);
      
      setState(() {
        _allNotifications.removeWhere((n) => n.id == notificationId);
        _notificationGroups = _groupNotificationsByDate();
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حذف الإشعار')),
      );
    } catch (e) {
      print('Error deleting notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل حذف الإشعار')),
      );
    }
  }
  
  void _showClearDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('مسح جميع الإشعارات'),
        content: Text('هل أنت متأكد من رغبتك في مسح جميع الإشعارات؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _clearAllNotifications();
            },
            child: Text('مسح'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _clearAllNotifications() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      // Show loading indicator
      setState(() {
        _isLoading = true;
      });
      
      // Use the service to delete all notifications
      await _notificationService.deleteAllNotifications();
      
      // Clear local lists
      setState(() {
        _allNotifications.clear();
        _notificationGroups.clear();
        _isLoading = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم مسح جميع الإشعارات')),
      );
    } catch (e) {
      print('Error clearing notifications: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل مسح الإشعارات')),
      );
    }
  }
  
  Color _getNotificationColor(String type) {
    switch (type) {
      case 'like':
        return Colors.red;
      case 'comment':
        return Colors.blue;
      case 'follow':
        return Colors.purple;
      case 'rating':
        return Colors.amber;
      case 'new_post':
        return Colors.green;
      case 'comment_like':
        return Colors.pink;
      // Chat notifications
      case 'chat_message':
        return Colors.indigo;
      case 'chat_image':
        return Colors.cyan;
      case 'chat_file':
        return Colors.deepPurple;
      // ألوان إشعارات الاستشارات
      case 'consultation':
      case 'consultation_status':
      case 'consultation_datetime':
      case 'consultation_message':
      case 'consultation_completed':
        return Colors.teal;
      case 'engineer_rating':
        return Colors.deepOrange;
      default:
        return Colors.grey;
    }
  }
  
  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'comment':
        return Icons.comment;
      case 'follow':
        return Icons.person_add;
      case 'rating':
        return Icons.star;
      case 'new_post':
        return Icons.post_add;
      case 'comment_like':
        return Icons.thumb_up;
      // Chat notifications
      case 'chat_message':
        return Icons.message;
      case 'chat_image':
        return Icons.image;
      case 'chat_file':
        return Icons.attach_file;
      // أيقونات إشعارات الاستشارات
      case 'consultation':
        return Icons.question_answer;
      case 'consultation_status':
        return Icons.update;
      case 'consultation_datetime':
        return Icons.event;
      case 'consultation_message':
        return Icons.chat_bubble;
      case 'consultation_completed':
        return Icons.check_circle;
      case 'engineer_rating':
        return Icons.star_rate;
      default:
        return Icons.notifications;
    }
  }
  
  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);
    
    if (difference.inSeconds < 60) {
      return 'الآن';
    } else if (difference.inMinutes < 60) {
      return 'منذ ${difference.inMinutes} دقيقة';
    } else if (difference.inHours < 24) {
      return 'منذ ${difference.inHours} ساعة';
    } else if (difference.inDays < 7) {
      return 'منذ ${difference.inDays} يوم';
    } else {
      return DateFormat.yMMMd('ar').format(timestamp);
    }
  }
}