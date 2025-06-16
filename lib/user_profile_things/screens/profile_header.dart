import 'dart:math' as Math;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/services/app_notification_service.dart';
import 'package:green_land_firebase/user_profile_things/dialogs/followers_dialog.dart';
import 'package:green_land_firebase/user_profile_things/dialogs/following_dialog.dart';
import 'package:green_land_firebase/user_profile_things/utils/profile_utils.dart';

class ProfileHeader extends StatefulWidget {
  final Map<String, dynamic> userData;
  final Color cardColor;
  final Color primaryColor;
  final Color textColor;
  final Color? secondaryTextColor;
  final String userId;
  final bool isCurrentUser;
  final Stream<int> postCountStream;
  final VoidCallback onSettingsTap;

  const ProfileHeader({
    Key? key,
    required this.userData,
    required this.cardColor,
    required this.primaryColor,
    required this.textColor,
    this.secondaryTextColor,
    required this.userId,
    required this.isCurrentUser,
    required this.postCountStream,
    required this.onSettingsTap,
  }) : super(key: key);

  @override
  _ProfileHeaderState createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<ProfileHeader> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  bool _isFollowing = false;
  bool _isProcessingFollow = false;

  @override
  void initState() {
    super.initState();
    if (!widget.isCurrentUser) {
      _checkIfFollowing();
    }
  }

  // FIXED METHOD: Updated to check multiple sources for follow status
  Future<void> _checkIfFollowing() async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      // First check the users collection for the most accurate data
      final currentUserDoc = await _firestore.collection('users').doc(currentUserId).get();
      if (currentUserDoc.exists && currentUserDoc.data() != null) {
        final userData = currentUserDoc.data()!;
        
        if (userData.containsKey('following') && userData['following'] is List) {
          // Check if target user is in the following list
          List<dynamic> following = userData['following'];
          if (following.contains(widget.userId)) {
            setState(() {
              _isFollowing = true;
            });
            return;
          }
        }
      }
      
      // Next, check the following collection
      final followingDoc = await _firestore
          .collection('following')
          .doc(currentUserId)
          .get();
      
      if (followingDoc.exists && followingDoc.data() != null) {
        final followingData = followingDoc.data()!;
        
        if (followingData.containsKey('userIds') && followingData['userIds'] is List) {
          List<dynamic> userIds = followingData['userIds'];
          if (userIds.contains(widget.userId)) {
            setState(() {
              _isFollowing = true;
            });
            return;
          }
        }
      }
      
      // Finally, check the old way with followers collection
      final docSnapshot = await _firestore
          .collection('followers')
          .doc(widget.userId)
          .collection('userFollowers')
          .doc(currentUserId)
          .get();
      
      setState(() {
        _isFollowing = docSnapshot.exists;
      });
    } catch (e) {
      print('Error checking follow status: $e');
    }
  }

  // This will provide real-time updates on follow status
  Stream<bool> getFollowingStatusStream() {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) {
      return Stream.value(false);
    }
    
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists || snapshot.data() == null) {
            return false;
          }
          
          final userData = snapshot.data()!;
          if (userData.containsKey('following') && userData['following'] is List) {
            List<dynamic> following = userData['following'];
            return following.contains(widget.userId);
          }
          
          return false;
        });
  }

  Future<void> _toggleFollow() async {
    if (_isProcessingFollow) return;
    setState(() {
      _isProcessingFollow = true;
    });
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('يجب تسجيل الدخول أولاً'))
        );
        return;
      }
      
      // Get username for notification
      String username = 'User';
      try {
        final userDoc = await _firestore.collection('users').doc(currentUserId).get();
        if (userDoc.exists && userDoc.data()?['username'] != null) {
          username = userDoc.data()?['username'];
        }
      } catch (e) {
        print("Error fetching username: $e");
      }
      
      // References
      final currentUserRef = _firestore.collection('users').doc(currentUserId);
      final targetUserRef = _firestore.collection('users').doc(widget.userId);

      // Get current follower and following counts
      final userDoc = await targetUserRef.get();
      final currentUserDoc = await currentUserRef.get();
      
      // Check if already following - get this from FireStore itself to ensure sync
      bool isFollowing = false;
      if (currentUserDoc.exists && currentUserDoc.data() != null) {
        final userData = currentUserDoc.data()!;
        if (userData.containsKey('following') && userData['following'] is List) {
          // Check if target user is in the following list
          List<dynamic> following = userData['following'];
          isFollowing = following.contains(widget.userId);
        }
      }
      
      // Extract follower count from ProfileUtils
      int followerCount = ProfileUtils.getFollowerCount(userDoc);
      
      // Extract following count from ProfileUtils
      int followingCount = ProfileUtils.getFollowingCount(currentUserDoc);
      
      if (isFollowing) {
        // Unfollow
      
        // Update arrays for relationships
        await currentUserRef.update({
          'following': FieldValue.arrayRemove([widget.userId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayRemove([currentUserId])
        });
        
        // Update integer counts
        await currentUserRef.update({
          'followingCount': Math.max(0, followingCount - 1)
        });
        
        await targetUserRef.update({
          'followersCount': Math.max(0, followerCount - 1)
        });
        
        // Also update the dedicated followers and following collections if they exist
        try {
          // Update the followers collection - OLD WAY
          await _firestore
              .collection('followers')
              .doc(widget.userId)
              .collection('userFollowers')
              .doc(currentUserId)
              .delete();
              
          await _firestore
              .collection('following')
              .doc(currentUserId)
              .collection('userFollowing')
              .doc(widget.userId)
              .delete();
          
          // Update the followers collection - NEW WAY
          final followersDoc = await _firestore.collection('followers').doc(widget.userId).get();
          if (followersDoc.exists) {
            await _firestore.collection('followers').doc(widget.userId).update({
              'userIds': FieldValue.arrayRemove([currentUserId])
            });
          }
          
          // Update the following collection - NEW WAY
          final followingDoc = await _firestore.collection('following').doc(currentUserId).get();
          if (followingDoc.exists) {
            await _firestore.collection('following').doc(currentUserId).update({
              'userIds': FieldValue.arrayRemove([widget.userId])
            });
          }
        } catch (e) {
          print("Error updating followers/following collections: $e");
        }
      } else {
        // Follow
        
        // Update arrays for relationships
        await currentUserRef.update({
          'following': FieldValue.arrayUnion([widget.userId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayUnion([currentUserId])
        });
        
        // Update integer counts
        await currentUserRef.update({
          'followingCount': followingCount + 1
        });
        
        await targetUserRef.update({
          'followersCount': followerCount + 1
        });
        
        // Also update the dedicated followers and following collections
        try {
          // Update the followers collection - OLD WAY
          await _firestore
              .collection('followers')
              .doc(widget.userId)
              .collection('userFollowers')
              .doc(currentUserId)
              .set({'timestamp': FieldValue.serverTimestamp()});
              
          await _firestore
              .collection('following')
              .doc(currentUserId)
              .collection('userFollowing')
              .doc(widget.userId)
              .set({'timestamp': FieldValue.serverTimestamp()});
          
          // Create or update followers document - NEW WAY
          final followersDoc = await _firestore.collection('followers').doc(widget.userId).get();
          if (followersDoc.exists) {
            await _firestore.collection('followers').doc(widget.userId).update({
              'userIds': FieldValue.arrayUnion([currentUserId])
            });
          } else {
            await _firestore.collection('followers').doc(widget.userId).set({
              'userIds': [currentUserId]
            });
          }
          
          // Create or update following document - NEW WAY  
          final followingDoc = await _firestore.collection('following').doc(currentUserId).get();
          if (followingDoc.exists) {
            await _firestore.collection('following').doc(currentUserId).update({
              'userIds': FieldValue.arrayUnion([widget.userId])
            });
          } else {
            await _firestore.collection('following').doc(currentUserId).set({
              'userIds': [widget.userId]
            });
          }
        } catch (e) {
          print("Error updating followers/following collections: $e");
        }
        
        // Send follow notification
        try {
          final notificationService = AppNotificationService();
          await notificationService.sendFollowNotification(
            followedUserId: widget.userId,
            followerName: username,
          );
        } catch (e) {
          print("Error sending follow notification: $e");
        }
      }
      
      // Use the actual state from Firestore directly instead of toggling local state
      final updatedUserDoc = await _firestore.collection('users').doc(currentUserId).get();
      bool newFollowState = ProfileUtils.checkFollowState(updatedUserDoc, widget.userId);
      
      // Update local state
      setState(() {
        _isFollowing = newFollowState;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newFollowState ? 'تمت المتابعة بنجاح' : 'تم إلغاء المتابعة'),
          backgroundColor: Theme.of(context).primaryColor,
        ),
      );
    } catch (e) {
      print('Error toggling follow: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('حدث خطأ أثناء تحديث المتابعة'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isProcessingFollow = false;
      });
    }
  }

  // Show followers list in a dialog
  void _showFollowersList() {
    showDialog(
      context: context,
      builder: (context) => FollowersDialog(userId: widget.userId),
    );
  }

  // Show following list in a dialog
  void _showFollowingList() {
    showDialog(
      context: context,
      builder: (context) => FollowingDialog(userId: widget.userId),
    );
  }

  Widget _buildStatItem(String count, String label, IconData icon) {
    return Column(
      children: [
        Icon(
          icon,
          color: widget.primaryColor,
          size: 22,
        ),
        SizedBox(height: 6),
        Text(
          count,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: widget.textColor,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: widget.secondaryTextColor,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Check if user is an agricultural engineer
    bool isEngineer = false;
    
    // Check different fields to determine if user is an engineer
    if (widget.userData.containsKey('role') && 
        widget.userData['role'] == 'agricultural engineer') {
      isEngineer = true;
    } else if (widget.userData.containsKey('userType') && 
               widget.userData['userType'] == 'agricultural engineer') {
      isEngineer = true;
    } else if (widget.userData.containsKey('displayName') && 
               widget.userData['displayName'] == 'agricultural') {
      isEngineer = true;
    }
    
    // Get rating if available
    double rating = 0.0;
    if (widget.userData.containsKey('averageRating')) {
      if (widget.userData['averageRating'] is num) {
        rating = (widget.userData['averageRating'] as num).toDouble();
      } else if (widget.userData['averageRating'] is String) {
        rating = double.tryParse(widget.userData['averageRating'].toString()) ?? 0.0;
      }
    }

    return Container(
      padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: widget.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Profile section with improved layout
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile Image
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.primaryColor,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: widget.userData['profileImageUrl'] ?? 'https://via.placeholder.com/150',
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Center(
                      child: CircularProgressIndicator(
                        color: widget.primaryColor,
                      ),
                    ),
                    errorWidget: (context, url, error) {
                      print('Error loading profile image: $error');
                      // Show the first letter of username as fallback
                      final username = widget.userData['username'] ?? 'User';
                      return Container(
                        color: widget.primaryColor.withOpacity(0.2),
                        child: Center(
                          child: Text(
                            username.isNotEmpty ? username[0].toUpperCase() : "U",
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.bold,
                              color: widget.primaryColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              SizedBox(width: 20),
              
              // User Info with enhanced styling
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.userData['username'] ?? 'User',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: widget.textColor,
                      ),
                    ),
                    
                    SizedBox(height: 6),
                    
                    // User type badge - theme supported
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.primaryColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isEngineer ? 'مهندس زراعي' : 'مزارع',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: widget.primaryColor,
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 8),
                    
                    // Bio text
                    Text(
                      widget.userData['bio'] ?? 'لا توجد معلومات متاحة',
                      style: TextStyle(
                        fontSize: 14,
                        color: widget.secondaryTextColor,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    
                    SizedBox(height: 12),
                    
                    // Only show Follow/Unfollow button for other users
                    if (!widget.isCurrentUser)
                      StreamBuilder<bool>(
                        stream: getFollowingStatusStream(),
                        builder: (context, snapshot) {
                          // Use local state if stream isn't ready yet
                          bool isFollowing = snapshot.hasData ? 
                              snapshot.data! : _isFollowing;
                          
                          return ElevatedButton(
                            onPressed: _isProcessingFollow ? null : _toggleFollow,
                            child: _isProcessingFollow
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    isFollowing ? 'إلغاء المتابعة' : 'متابعة',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isFollowing ? Colors.grey : widget.primaryColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              elevation: 2,
                            ),
                          );
                        }
                      ),
                  ],
                ),
              ),
            ],
          ),
          
          // Rating Section - ONLY for agricultural engineers
          if (isEngineer)
            Container(
              margin: EdgeInsets.only(top: 16),
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.amber.withOpacity(0.3),
                  width: 1,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.amber.withOpacity(0.1), 
                    Colors.amber.withOpacity(0.2)
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withOpacity(0.1),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.star,
                    color: Colors.amber,
                    size: 28,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'تقييم المهندس: ${rating.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade800,
                    ),
                  ),
                  SizedBox(width: 10),
                  // Star rating visualization with cool amber colors
                  Row(
                    children: List.generate(5, (index) {
                      return Icon(
                        index < rating.floor() 
                            ? Icons.star 
                            : (index < rating.ceil() && index >= rating.floor()) 
                                ? Icons.star_half 
                                : Icons.star_border,
                        color: Colors.amber,
                        size: 20,
                      );
                    }),
                  ),
                ],
              ),
            ),
          
          SizedBox(height: 20),
          
          // Stats Section with improved styling
          Container(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: widget.primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Post count with real-time updates
                StreamBuilder<int>(
                  stream: widget.postCountStream,
                  builder: (context, snapshot) {
                    return GestureDetector(
                      child: _buildStatItem(
                        snapshot.hasData ? snapshot.data.toString() : '0',
                        'منشورات',
                        Icons.grid_on,
                      ),
                    );
                  }
                ),
                
                // Vertical divider
                Container(
                  height: 40,
                  width: 1,
                  color: widget.secondaryTextColor?.withOpacity(0.3),
                ),
                
                // Followers stat with tap action to show dialog
                GestureDetector(
                  onTap: _showFollowersList,
                  child: StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(widget.userId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      int followersCount = 0;
                      if (snapshot.hasData) {
                        followersCount = ProfileUtils.getFollowerCount(snapshot.data!);
                      }
                      return _buildStatItem(
                        followersCount.toString(),
                        'متابعون',
                        Icons.people,
                      );
                    }
                  ),
                ),
                
                // Vertical divider
                Container(
                  height: 40,
                  width: 1,
                  color: widget.secondaryTextColor?.withOpacity(0.3),
                ),
                
                // Following with tap action to show dialog
                GestureDetector(
                  onTap: _showFollowingList,
                  child: StreamBuilder<DocumentSnapshot>(
                    stream: _firestore.collection('users').doc(widget.userId).snapshots(),
                    builder: (context, snapshot) {
                      int followingCount = 0;
                      if (snapshot.hasData && snapshot.data != null) {
                        followingCount = ProfileUtils.getFollowingCount(snapshot.data!);
                      }
                      return _buildStatItem(
                        followingCount.toString(),
                        'يتابع',
                        Icons.person_add,
                      );
                    }
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}