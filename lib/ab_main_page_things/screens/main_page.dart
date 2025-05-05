import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:green_land_firebase/ab_main_page_things/cards/post_card.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/user_service.dart';
import 'package:green_land_firebase/ab_main_page_things/utils/string_helper.dart';
import 'package:green_land_firebase/all_consultation_things/consultation_page.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:green_land_firebase/message_and_chat/message_page.dart';
import 'package:green_land_firebase/post_all/create_post.dart';
import 'package:green_land_firebase/screens/notifications_screen.dart' show NotificationsScreen;
import 'package:green_land_firebase/services/notification_service.dart';
import 'package:green_land_firebase/settings_files/settings.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/usersearch.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:green_land_firebase/wedgites/notification_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MainPage extends StatefulWidget {
  final String username;
  final String userType;
  
  const MainPage({
    Key? key, 
    required this.username, 
    required this.userType
  }) : super(key: key);

  @override
  _MainPageState createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final NotificationService _notificationService = NotificationService();
  
  List<Post> _posts = [];
  Set<String> _likedPosts = {};
  Set<String> _followingUsers = {};
  bool _isLoading = true;
  String _profileImageUrl = '';
  
  @override
  void initState() {
    super.initState();
    _initializeData();
  }
  
  Future<void> _initializeData() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Load data in parallel for better performance
      await Future.wait([
        _loadFollowingUsers(),
        _loadLikedPosts(),
        _loadUserProfileImage(),
      ]);
      
      // Load posts after we have the following and liked data
      await _loadPosts();
    } catch (e) {
      debugPrint("Error initializing data: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _loadFollowingUsers() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null && userData['following'] != null) {
        setState(() {
          _followingUsers = Set<String>.from(userData['following'] ?? []);
        });
      }
    } catch (e) {
      debugPrint("Error loading following users: $e");
    }
  }
  
  Future<void> _loadLikedPosts() async {
    try {
      final likedPosts = await _userService.getLikedPosts();
      setState(() {
        _likedPosts = likedPosts;
      });
    } catch (e) {
      debugPrint("Error loading liked posts: $e");
    }
  }
  
  Future<void> _loadUserProfileImage() async {
    try {
      final userData = await _userService.getCurrentUserData();
      if (userData != null && userData['profileImageUrl'] != null) {
        setState(() {
          _profileImageUrl = userData['profileImageUrl'];
        });
      }
    } catch (e) {
      debugPrint("Error loading profile image: $e");
    }
  }
  
  Future<void> _loadPosts() async {
    try {
      final posts = await _postService.getPosts();
      
      if (mounted) {
        setState(() {
          _posts = posts;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading posts: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("حدث خطأ أثناء تحميل المنشورات"))
        );
      }
    }
  }
  
  Future<void> _refresh() async {
    // Refresh everything
    await _initializeData();
  }

  void _navigateToCreatePost() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePostPage(),
      ),
    );
  
    // Only refresh posts - don't create new post
    _refresh();
  }
  
void _logout() {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('تسجيل الخروج'),
      content: Text('هل أنت متأكد من رغبتك في تسجيل الخروج؟'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('إلغاء', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed: () async {
            // Clear login state
            SharedPreferences prefs = await SharedPreferences.getInstance();
            await prefs.remove('is_logged_in');
            await prefs.remove('user_email');
            
            await _userService.logout();
            
            // Replace the entire navigation stack with just the LoginPage
            // This ensures there's no back button/history
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => LoginPage()),
              (Route<dynamic> route) => false, // Remove all previous routes
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
          ),
          child: Text('تسجيل الخروج', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}
  
  void _navigateToMessaging() {
    Navigator.pop(context); // Close the drawer first
    
    // Simple loading indicator before navigation
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
    child: PlantLoadingIndicator(),
      ),
    );
    
    // Short delay to show loading indicator
    Future.delayed(Duration(milliseconds: 500), () {
      Navigator.pop(context); // Close loading dialog
      
      // Navigate to MessagingPage
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MessagingPage(),
        ),
      );
    });
  }
  
  Widget _buildDrawer() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final userEmail = FirebaseAuth.instance.currentUser?.email ?? '';
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    
    return Drawer(
      elevation: 10.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDarkMode 
              ? [Colors.grey[900]!, Colors.grey[850]!]
              : [Colors.white, Colors.grey[50]!],
          ),
        ),
        child: Column(
          children: [
            // Stylish drawer header with user information from Firestore
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(userId).snapshots(),
              builder: (context, snapshot) {
                // Default values if data isn't loaded yet
                String username = 'Loading...';
                String userType = widget.userType;
                String? profileImageUrl;
                
                // Update values if data is available
                if (snapshot.hasData && snapshot.data != null) {
                  Map<String, dynamic>? userData = snapshot.data!.data() as Map<String, dynamic>?;
                  if (userData != null) {
                    username = userData['username'] ?? 'User';
                    userType = userData['userType'] ?? userData['role'] ?? widget.userType;
                    profileImageUrl = userData['profileImageUrl'];
                  }
                }
                
                // Translate userType to Arabic
                String arabicUserType = StringHelper.getUserTypeInArabic(userType);
                
                return Container(
                  padding: EdgeInsets.only(top: 50, bottom: 25),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [primaryColor, primaryColor.withOpacity(0.8)],
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(30),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.3),
                        blurRadius: 10,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  width: double.infinity,
                  child: Column(
                    children: [
                      // Profile picture with CachedNetworkImage
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 15,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: profileImageUrl != null && profileImageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: profileImageUrl,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => PlantLoadingIndicator(),
                                errorWidget: (context, url, error) => Center(
                                  child: Text(
                                    username.isNotEmpty ? username[0].toUpperCase() : "U",
                                    style: TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            : Center(
                                child: Text(
                                  username.isNotEmpty ? username[0].toUpperCase() : "U",
                                  style: TextStyle(
                                    fontSize: 42,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                        ),
                      ),
                      SizedBox(height: 18),
                      
                      // Username from Firestore
                      Text(
                        username,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              blurRadius: 2,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      
                      SizedBox(height: 6),
                      
                      // Email
                      Text(
                        userEmail,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      
                      SizedBox(height: 10),
                      
                      // User type badge - display Arabic userType
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.5),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          arabicUserType, // Using translated Arabic user type
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            
            // Menu items with improved styling
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(vertical: 10),
                children: [
                  _buildMenuItem(
                    icon: Icons.home_rounded,
                    title: 'الصفحة الرئيسية',
                    onTap: () => Navigator.pop(context),
                    isDarkMode: isDarkMode,
                    primaryColor: primaryColor,
                  ),
                  
                  _buildMenuItem(
                    icon: Icons.person_rounded,
                    title: 'الملف الشخصي',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => UserProfilePage(
                            userId: FirebaseAuth.instance.currentUser?.uid ?? '',
                            isCurrentUser: true, initialPostId: '',
                          ),
                        ),
                      ).then((_) => _refresh());
                    },
                    isDarkMode: isDarkMode,
                    primaryColor: primaryColor,
                  ),
                  
                  // Consultation Page menu item
                  _buildMenuItem(
                    icon: Icons.calendar_today_rounded,
                    title: 'الاستشارات',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => ConsultationsScreen()),
                      );
                    },
                                       isDarkMode: isDarkMode,
                    primaryColor: primaryColor,
                  ),
                  
                  _buildMenuItem(
                    icon: Icons.message_rounded,
                    title: 'الرسائل',
                    onTap: _navigateToMessaging,
                    isDarkMode: isDarkMode,
                    primaryColor: primaryColor,
                  ),
                  
                  _buildMenuItem(
                    icon: Icons.settings_rounded,
                    title: 'الإعدادات',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => SettingsPage()),
                      );
                    },
                    isDarkMode: isDarkMode,
                    primaryColor: primaryColor,
                  ),
                ],
              ),
            ),
            
            // Logout button with special styling
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.red.shade300, Colors.red.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.3),
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _logout,
                  borderRadius: BorderRadius.circular(15),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 15),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'تسجيل الخروج',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required bool isDarkMode,
    required Color primaryColor,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        boxShadow: [
          BoxShadow(
            color: isDarkMode ? Colors.black12 : Colors.grey.withOpacity(0.2), 
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 20),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: primaryColor,
                  size: 24,
                ),
                SizedBox(width: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: isDarkMode ? Colors.white : Colors.grey[800],
                  ),
                ),
                Spacer(),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildPostList() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey;
    
    if (_isLoading) {
      return Center(
    child: PlantLoadingIndicator(),
      );
    }
    
    if (_posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.post_add,
              size: 80,
              color: secondaryTextColor,
            ),
            SizedBox(height: 16),
            Text(
              'لا توجد منشورات حتى الآن',
              style: TextStyle(
                fontSize: 18,
                color: secondaryTextColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'كن أول من يضيف منشورًا جديدًا!',
              style: TextStyle(
                fontSize: 16,
                color: secondaryTextColor,
              ),
            ),
            SizedBox(height: 24),
            ElevatedButton(
              onPressed: _navigateToCreatePost,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'إضافة منشور',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    
    // Use ListView.builder for efficient rendering
    return ListView.builder(
      itemCount: _posts.length,
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      // Use a key to help Flutter identify which items have changed, moved, or been removed
      // This can improve performance when items are added or removed
      key: PageStorageKey('post_list'),
      itemBuilder: (context, index) {
        final post = _posts[index];
        return PostCard(
          post: post,
          isLiked: _likedPosts.contains(post.id),
          isFollowing: _followingUsers.contains(post.userId),
          onPostUpdated: () {
            // Simple refresh for now
            _refresh();
          },
        );
      },
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
      
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: primaryColor,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Green',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                color: Colors.white,
              ),
            ),
            SizedBox(width: 8),
            Icon(
              Icons.eco_rounded,
              color: Colors.white,
              size: 32,
            ),
            SizedBox(width: 8),
            Text(
              'Land',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                color: Colors.white,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          // Replace the notification icon with NotificationBadge
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: NotificationBadge(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => NotificationsScreen(),
                  ),
                ).then((_) => _refresh()); // Refresh posts when returning
              },
              child: Icon(Icons.notifications, color: Colors.white),
            ),
          ),
         IconButton(
           icon: Icon(Icons.search, color: Colors.white),
           onPressed: () {
             // Navigate to search page
             Navigator.push(
               context, 
               MaterialPageRoute(builder: (context) => UserSearchPage()),
             );
           },
         ),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.white),
            onPressed: _refresh,
          ),
        ],
      ),
      drawer: _buildDrawer(),
      // Use RefreshIndicator to allow pull-to-refresh
      body: RefreshIndicator(
        onRefresh: _refresh,
        color: primaryColor,
        child: _buildPostList(),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToCreatePost,
        child: Icon(Icons.add, color: Colors.white),
        backgroundColor: primaryColor,
        elevation: 6,
      ),
    );
  }
}

