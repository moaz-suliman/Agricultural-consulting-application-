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

  Future<void> _checkIfFollowing() async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;
      
      final currentUserDoc = await _firestore.collection('users').doc(currentUserId).get();
      if (currentUserDoc.exists && currentUserDoc.data() != null) {
        final userData = currentUserDoc.data()!;
        
        if (userData.containsKey('following') && userData['following'] is List) {
          List<dynamic> following = userData['following'];
          if (following.contains(widget.userId)) {
            setState(() {
              _isFollowing = true;
            });
            return;
          }
        }
      }
      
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
      
      String username = 'User';
      try {
        final userDoc = await _firestore.collection('users').doc(currentUserId).get();
        if (userDoc.exists && userDoc.data()?['username'] != null) {
          username = userDoc.data()?['username'];
        }
      } catch (e) {
        print("Error fetching username: $e");
      }
      
      final currentUserRef = _firestore.collection('users').doc(currentUserId);
      final targetUserRef = _firestore.collection('users').doc(widget.userId);

      final userDoc = await targetUserRef.get();
      final currentUserDoc = await currentUserRef.get();
      
      bool isFollowing = false;
      if (currentUserDoc.exists && currentUserDoc.data() != null) {
        final userData = currentUserDoc.data()!;
        if (userData.containsKey('following') && userData['following'] is List) {
          List<dynamic> following = userData['following'];
          isFollowing = following.contains(widget.userId);
        }
      }
      
      int followerCount = ProfileUtils.getFollowerCount(userDoc);
      int followingCount = ProfileUtils.getFollowingCount(currentUserDoc);
      
      if (isFollowing) {
        await currentUserRef.update({
          'following': FieldValue.arrayRemove([widget.userId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayRemove([currentUserId])
        });
        
        await currentUserRef.update({
          'followingCount': Math.max(0, followingCount - 1)
        });
        
        await targetUserRef.update({
          'followersCount': Math.max(0, followerCount - 1)
        });
        
        try {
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
          
          final followersDoc = await _firestore.collection('followers').doc(widget.userId).get();
          if (followersDoc.exists) {
            await _firestore.collection('followers').doc(widget.userId).update({
              'userIds': FieldValue.arrayRemove([currentUserId])
            });
          }
          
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
        await currentUserRef.update({
          'following': FieldValue.arrayUnion([widget.userId])
        });
        
        await targetUserRef.update({
          'followers': FieldValue.arrayUnion([currentUserId])
        });
        
        await currentUserRef.update({
          'followingCount': followingCount + 1
        });
        
        await targetUserRef.update({
          'followersCount': followerCount + 1
        });
        
        try {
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
      
      final updatedUserDoc = await _firestore.collection('users').doc(currentUserId).get();
      bool newFollowState = ProfileUtils.checkFollowState(updatedUserDoc, widget.userId);
      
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

  void _showFollowersList() {
    showDialog(
      context: context,
      builder: (context) => FollowersDialog(userId: widget.userId),
    );
  }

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
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    // Check if user is an agricultural engineer
    bool isEngineer = false;
    if (widget.userData.containsKey('role') && 
        widget.userData['role'] == 'مهندس زراعي') {
      isEngineer = true;
    } else if (widget.userData.containsKey('userType') && 
               widget.userData['userType'] == 'مهندس زراعي') {
      isEngineer = true;
    } else if (widget.userData.containsKey('userType') && 
               widget.userData['userType'] == 'agricultural engineer') {
      isEngineer = true;
    }
    
    // Check verification status (only for engineers)
    bool isVerified = false;
    if (isEngineer && widget.userData.containsKey('isVerified')) {
      isVerified = widget.userData['isVerified'] == true;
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
          // Main Profile Section
          Container(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                // Profile Picture and Basic Info
                Row(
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
                              strokeWidth: 2,
                            ),
                          ),
                          errorWidget: (context, url, error) {
                            final username = widget.userData['username'] ?? 'المستخدم';
                            return Container(
                              color: widget.primaryColor.withOpacity(0.2),
                              child: Center(
                                child: Text(
                                  username.isNotEmpty ? username[0].toUpperCase() : "م",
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
                    
                    // User Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Username
                          Text(
                            widget.userData['username'] ?? 'المستخدم',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: widget.textColor,
                            ),
                          ),
                          
                          SizedBox(height: 8),
                          
                          // User Type and Verification Status Row
                          Row(
                            children: [
                              // User type badge
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: widget.primaryColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: widget.primaryColor.withOpacity(0.3),
                                    width: 1,
                                  ),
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
                              
                              // Verification badge - only for engineers
                              if (isEngineer) ...[
                                SizedBox(width: 8),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isVerified 
                                        ? (isDarkMode ? Colors.green.shade700 : Colors.green.shade100)
                                        : (isDarkMode ? Colors.orange.shade700 : Colors.orange.shade100),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isVerified 
                                          ? (isDarkMode ? Colors.green.shade500 : Colors.green.shade300)
                                          : (isDarkMode ? Colors.orange.shade500 : Colors.orange.shade300),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isVerified ? Icons.verified : Icons.pending,
                                        color: isVerified 
                                            ? (isDarkMode ? Colors.green.shade200 : Colors.green.shade800)
                                            : (isDarkMode ? Colors.orange.shade200 : Colors.orange.shade800),
                                        size: 14,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        isVerified ? 'موثق' : 'غير موثق',
                                        style: TextStyle(
                                          color: isVerified 
                                              ? (isDarkMode ? Colors.green.shade200 : Colors.green.shade800)
                                              : (isDarkMode ? Colors.orange.shade200 : Colors.orange.shade800),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          
                          SizedBox(height: 12),
                          
                          // Bio text
                          Text(
                            widget.userData['bio'] ?? 'لا توجد معلومات متاحة',
                            style: TextStyle(
                              fontSize: 14,
                              color: widget.secondaryTextColor,
                              height: 1.4,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                SizedBox(height: 20),
                
                // Follow Button - only for other users
                if (!widget.isCurrentUser)
                  StreamBuilder<bool>(
                    stream: getFollowingStatusStream(),
                    builder: (context, snapshot) {
                      bool isFollowing = snapshot.hasData ? snapshot.data! : _isFollowing;
                      
                      return SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isProcessingFollow ? null : _toggleFollow,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isFollowing 
                                ? (isDarkMode ? Colors.grey[700] : Colors.grey[300])
                                : widget.primaryColor,
                            foregroundColor: isFollowing 
                                ? (isDarkMode ? Colors.white : Colors.black87)
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 12),
                            elevation: 2,
                          ),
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
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      );
                    }
                  ),
              ],
            ),
          ),
          
          // Rating Section - ONLY for verified engineers
          if (isEngineer && isVerified)
            Container(
              margin: EdgeInsets.symmetric(horizontal: 24),
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.amber.withOpacity(0.1),
                    Colors.amber.withOpacity(0.2),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.amber.withOpacity(0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withOpacity(0.1),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.star_rounded,
                    color: Colors.amber.shade700,
                    size: 24,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'تقييم الاستشارات: ${rating.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade800,
                    ),
                  ),
                  SizedBox(width: 8),
                  // Star rating visualization
                  Row(
                    children: List.generate(5, (index) {
                      return Icon(
                        index < rating.floor() 
                            ? Icons.star_rounded
                            : (index < rating.ceil() && index >= rating.floor()) 
                                ? Icons.star_half_rounded
                                : Icons.star_outline_rounded,
                        color: Colors.amber.shade600,
                        size: 18,
                      );
                    }),
                  ),
                ],
              ),
            ),
          
          // Stats Section
          Container(
            margin: EdgeInsets.all(24),
            padding: EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            decoration: BoxDecoration(
              color: isDarkMode 
                  ? widget.primaryColor.withOpacity(0.1)
                  : widget.primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: widget.primaryColor.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Post count
                StreamBuilder<int>(
                  stream: widget.postCountStream,
                  builder: (context, snapshot) {
                    return _buildStatItem(
                      snapshot.hasData ? snapshot.data.toString() : '0',
                      'منشورات',
                      Icons.grid_on_outlined,
                    );
                  }
                ),
                
                // Vertical divider
                Container(
                  height: 50,
                  width: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        widget.secondaryTextColor?.withOpacity(0.3) ?? Colors.grey.withOpacity(0.3),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                
                // Followers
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
                        Icons.people_outline,
                      );
                    }
                  ),
                ),
                
                // Vertical divider
                Container(
                  height: 50,
                  width: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        widget.secondaryTextColor?.withOpacity(0.3) ?? Colors.grey.withOpacity(0.3),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                
                // Following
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
                        Icons.person_add_outlined,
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