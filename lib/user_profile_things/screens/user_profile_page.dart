import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/settings_files/settings.dart';
import 'package:green_land_firebase/user_profile_things/screens/profile_header.dart';
import 'package:green_land_firebase/user_profile_things/tabs/about_tab.dart';
import 'package:green_land_firebase/user_profile_things/tabs/profile_tab.dart';
import 'package:green_land_firebase/user_profile_things/utils/posts_grid.dart';


class UserProfilePage extends StatefulWidget {
  final String userId;
  final bool isCurrentUser;
  final String? initialPostId;
  
  const UserProfilePage({
    Key? key,
    required this.userId,
    this.isCurrentUser = true, 
    required this.initialPostId,
  }) : super(key: key);

  @override
  _UserProfilePageState createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  bool _isLoading = true;
  int _postCount = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadUserPosts();
    
    // Add listener to tab controller if needed
    _tabController.addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      // Handle tab change
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Get user data stream for real-time updates
  Stream<DocumentSnapshot> getUserDataStream() {
    return _firestore.collection('users').doc(widget.userId).snapshots();
  }

  Future<void> _loadUserPosts() async {
    try {
      final querySnapshot = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: widget.userId)
          .orderBy('timestamp', descending: true)
          .get();
      
      setState(() {
        _postCount = querySnapshot.docs.length;
        _isLoading = false;
      });
      
    } catch (e) {
      print('Error loading user posts: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Get real-time post count
  Stream<int> getPostCountStream() {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: widget.userId)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  void _navigateToSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;
    final backgroundColor = theme.scaffoldBackgroundColor;
    final cardColor = theme.cardColor;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        centerTitle: true,
        title: StreamBuilder<DocumentSnapshot>(
          stream: getUserDataStream(),
          builder: (context, snapshot) {
            String title = widget.isCurrentUser ? 'الملف الشخصي' : 'الملف الشخصي';
            
            if (snapshot.hasData && snapshot.data != null) {
              final userData = snapshot.data!.data() as Map<String, dynamic>?;
              if (userData != null) {
                title = widget.isCurrentUser ? 'الملف الشخصي' : (userData['username'] ?? 'الملف الشخصي');
              }
            }
            
            return Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            );
          }
        ),
        actions: [
          if (widget.isCurrentUser)
            IconButton(
              icon: Icon(Icons.settings, color: Colors.white),
              onPressed: _navigateToSettings,
            ),
        ],
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: getUserDataStream(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(
              child: CircularProgressIndicator(
                color: primaryColor,
              ),
            );
          }
          
          final userData = snapshot.data!.data() as Map<String, dynamic>?;
          if (userData == null) {
            return Center(
              child: Text('لا توجد بيانات للمستخدم'),
            );
          }
          
          return Column(
            children: [
              ProfileHeader(
                userData: userData,
                cardColor: cardColor,
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
                userId: widget.userId,
                isCurrentUser: widget.isCurrentUser,
                postCountStream: getPostCountStream(),
                onSettingsTap: _navigateToSettings,
              ),
              ProfileTabs(
                tabController: _tabController,
                primaryColor: primaryColor,
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    PostsGrid(
                      userId: widget.userId,
                      cardColor: cardColor,
                    ),
                    AboutTab(
                      userId: widget.userId,
                      cardColor: cardColor,
                      textColor: textColor,
                      secondaryTextColor: secondaryTextColor,
                    ),
                  ],
                ),
              ),
            ],
          );
        }
      ),
    );
  }
}