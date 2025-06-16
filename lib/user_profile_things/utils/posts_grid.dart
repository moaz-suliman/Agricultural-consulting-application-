import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class PostsGrid extends StatelessWidget {
  final String userId;
  final Color cardColor;

  const PostsGrid({
    Key? key,
    required this.userId,
    required this.cardColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final FirebaseFirestore _firestore = FirebaseFirestore.instance;
    final PostService _postService = PostService();
    final primaryColor = Theme.of(context).primaryColor;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    
    // Use StreamBuilder instead of FutureBuilder for real-time updates
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: PlantLoadingIndicator(),);
        }
        
        if (snapshot.hasError) {
          return Center(child: Text('حدث خطأ في تحميل المنشورات'));
        }
        
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.photo_library, size: 80, color: Colors.grey),
                SizedBox(height: 16),
                Text(
                  'لا توجد منشورات بعد',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
              ],
            ),
          );
        }
        
        final userPosts = snapshot.data!.docs;
        
        return ListView.builder(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: userPosts.length,
          itemBuilder: (context, index) {
            final post = userPosts[index];
            final postId = post.id;
            final postData = post.data() as Map<String, dynamic>;
            
            // Extract reaction counts
            int likeCount = 0;
            if (postData.containsKey('reactions') && postData['reactions'] is Map) {
              final reactions = postData['reactions'] as Map;
              if (reactions.containsKey('like')) {
                likeCount = reactions['like'] is int ? reactions['like'] : 0;
              }
            }
            
            // Add a StreamBuilder for the current user's like status for this post
            // This ensures real-time updates to like status
            return StreamBuilder<DocumentSnapshot>(
              stream: currentUserId != null 
                ? _firestore
                    .collection('postLikes')
                    .doc(postId)
                    .collection('userLikes')
                    .doc(currentUserId)
                    .snapshots()
                : null,
              builder: (context, likeSnapshot) {
                // Determine if the post is liked by the current user
                bool isLiked = false;
                if (likeSnapshot != null && likeSnapshot.hasData && likeSnapshot.data != null) {
                  isLiked = likeSnapshot.data!.exists;
                }
                
                return GestureDetector(
                  onTap: () async {
                    // Show loading indicator
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => Center(
                        child: Container(
                          padding: EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: PlantLoadingIndicator(),
                        ),
                      ),
                    );
                    
                    try {
                      // Get the complete post data
                      final postDetails = await _postService.getPostById(postId);
                      
                      if (postDetails != null) {
                        // IMPORTANT: Update the post with the latest reaction data from Firestore
                        if (postData.containsKey('reactions') && postData['reactions'] is Map) {
                          postDetails.reactions = Map<String, int>.from(postData['reactions'] as Map);
                        }
                        
                        // Always refresh check for like status right before opening the post
                        if (currentUserId != null) {
                          final likeDoc = await _firestore
                              .collection('postLikes')
                              .doc(postId)
                              .collection('userLikes')
                              .doc(currentUserId)
                              .get();
                              
                          isLiked = likeDoc.exists;
                        }
                        
                        // Check following status
                        bool isFollowing = false;
                        if (currentUserId != null && postDetails.userId != currentUserId) {
                          final userDoc = await _firestore
                              .collection('users')
                              .doc(currentUserId)
                              .get();
                              
                          if (userDoc.exists && userDoc.data() != null) {
                            final userData = userDoc.data()!;
                            if (userData.containsKey('following') && userData['following'] is List) {
                              isFollowing = (userData['following'] as List).contains(postDetails.userId);
                            }
                          }
                        }
                        
                        // Close loading dialog
                        Navigator.of(context, rootNavigator: true).pop();
                        
                        // Navigate to detailed post
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DetailedPostPage(
                              post: postDetails,
                              isLiked: isLiked, // Use the freshly checked like status
                              isFollowing: isFollowing,
                              onPostUpdated: () {
                                // This will be called when the post is updated
                                // StreamBuilder will handle refreshing the UI
                              },
                            ),
                          ),
                        );
                      } else {
                        // Close loading dialog
                        Navigator.of(context, rootNavigator: true).pop();
                        
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('المنشور غير متوفر')),
                        );
                      }
                    } catch (e) {
                      // Close loading dialog
                      Navigator.of(context, rootNavigator: true).pop();
                      
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('حدث خطأ في فتح المنشور')),
                      );
                    }
                  },
                  child: Container(
                    margin: EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          offset: Offset(0, 2),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Post header with number
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(12),
                              topRight: Radius.circular(12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  'منشور #${index + 1}',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Spacer(),
                              // Post date if available
                              if (postData.containsKey('timestamp') && postData['timestamp'] != null)
                                Text(
                                  _getTimeAgo((postData['timestamp'] as Timestamp).toDate()),
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        
                        // Post content
                        Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            postData['content'] ?? '',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: postData['isBold'] == true ? FontWeight.bold : FontWeight.normal,
                              fontStyle: postData['isItalic'] == true ? FontStyle.italic : FontStyle.normal,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        
                        // Post stats with real-time data
                        Padding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Row(
                            children: [
                              // Likes with thumbs up icon - using the real-time color if liked
                              Icon(
                                Icons.thumb_up,
                                color: isLiked ? primaryColor : primaryColor.withOpacity(0.7),
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                likeCount.toString(),
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14,
                                ),
                              ),
                              
                              SizedBox(width: 16),
                              
                              // Comments
                              Icon(
                                Icons.comment,
                                color: primaryColor.withOpacity(0.7),
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                (postData['commentCount'] ?? 0).toString(),
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14,
                                ),
                              ),
                              
                              // If post has rating
                              if (postData.containsKey('rating') && 
                                  postData['rating'] != null && 
                                  postData['rating'] > 0) ...[
                                SizedBox(width: 16),
                                Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                  size: 18,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  (postData['rating'] as num).toStringAsFixed(1),
                                  style: TextStyle(
                                    color: Colors.amberAccent,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
  
  // Helper to convert timestamp to readable time ago format
  String _getTimeAgo(DateTime dateTime) {
    final Duration difference = DateTime.now().difference(dateTime);
    
    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()} سنة';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()} شهر';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} يوم';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ساعة';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} دقيقة';
    } else {
      return 'الآن';
    }
  }
}