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
import 'package:green_land_firebase/screens/notifications_screen.dart';
import 'package:green_land_firebase/settings_files/settings.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/usersearch.dart';
import 'package:green_land_firebase/wedgites/notification_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

// User data cache with memory management
class UserDataCache {
  static final Map<String, Map<String, dynamic>> _userData = {};
  static final Map<String, DateTime> _lastFetched = {};
  static final Map<String, String> _profileImageUrlCache = {};
  static const int _cacheDuration = 20; // minutes
  
  static Future<Map<String, dynamic>?> getUserData(String userId) async {
    final now = DateTime.now();
    
    if (_userData.containsKey(userId) && 
        _lastFetched.containsKey(userId) &&
        now.difference(_lastFetched[userId]!).inMinutes < _cacheDuration) {
      return _userData[userId];
    }
    
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      
      if (userDoc.exists) {
        final data = userDoc.data()!;
        _userData[userId] = data;
        _lastFetched[userId] = now;
        
        if (data.containsKey('profileImageUrl')) {
          _profileImageUrlCache[userId] = data['profileImageUrl'];
        }
        
        return data;
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching user data: $e");
      return _userData[userId];
    }
  }
  
  static String? getProfileImageUrl(String userId) {
    return _profileImageUrlCache[userId];
  }
  
  static void cleanCache() {
    final now = DateTime.now();
    final expiredKeys = <String>[];
    
    for (final entry in _lastFetched.entries) {
      if (now.difference(entry.value).inMinutes > _cacheDuration * 2) {
        expiredKeys.add(entry.key);
      }
    }
    
    for (final key in expiredKeys) {
      _userData.remove(key);
      _lastFetched.remove(key);
      _profileImageUrlCache.remove(key);
    }
  }
  
  static void clearCache([String? userId]) {
    if (userId != null) {
      _userData.remove(userId);
      _lastFetched.remove(userId);
      _profileImageUrlCache.remove(userId);
    } else {
      _userData.clear();
      _lastFetched.clear();
      _profileImageUrlCache.clear();
    }
  }
}

// Optimistic update manager
class OptimisticUpdateManager {
  final Map<String, bool> _pendingLikes = {};
  final Map<String, bool> _pendingFollows = {};
  final Map<String, bool> postLikeState = {};
  final Map<String, bool> userFollowState = {};
  final Map<String, Map<String, dynamic>> postRatingState = {};
  final List<Future<void> Function()> _pendingOperations = [];
  bool _isProcessingQueue = false;
  
  void togglePostLike(String postId, bool currentValue, Future<void> Function() serverOperation) {
    postLikeState[postId] = !currentValue;
    _pendingLikes[postId] = true;
    
    _queueOperation(() async {
      try {
        await serverOperation();
        _pendingLikes.remove(postId);
      } catch (e) {
        postLikeState[postId] = currentValue;
        _pendingLikes.remove(postId);
        debugPrint("Error toggling like for post $postId: $e");
      }
    });
  }
  
  void toggleUserFollow(String userId, bool currentValue, Future<void> Function() serverOperation) {
    userFollowState[userId] = !currentValue;
    _pendingFollows[userId] = true;
    
    _queueOperation(() async {
      try {
        await serverOperation();
        _pendingFollows.remove(userId);
      } catch (e) {
        userFollowState[userId] = currentValue;
        _pendingFollows.remove(userId);
        debugPrint("Error toggling follow for user $userId: $e");
      }
    });
  }
  
  void updatePostRating(String postId, double rating, int ratingCount, int? userRating) {
    postRatingState[postId] = {
      'rating': rating,
      'ratingCount': ratingCount,
      'userRating': userRating,
    };
  }
  
  Map<String, dynamic>? getPostRating(String postId) => postRatingState[postId];
  
  void _queueOperation(Future<void> Function() operation) {
    _pendingOperations.add(operation);
    _processQueue();
  }
  
  Future<void> _processQueue() async {
    if (_isProcessingQueue) return;
    
    _isProcessingQueue = true;
    
    while (_pendingOperations.isNotEmpty) {
      final operation = _pendingOperations.removeAt(0);
      await operation();
    }
    
    _isProcessingQueue = false;
  }
  
  bool isLikePending(String postId) => _pendingLikes.containsKey(postId);
  bool isFollowPending(String userId) => _pendingFollows.containsKey(userId);
  bool isPostLiked(String postId) => postLikeState[postId] ?? false;
  bool isUserFollowed(String userId) => userFollowState[userId] ?? false;
}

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

class _MainPageState extends State<MainPage> with AutomaticKeepAliveClientMixin {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final OptimisticUpdateManager _updateManager = OptimisticUpdateManager();
  
  List<Post> _posts = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMorePosts = true;
  int _currentPage = 0;
  final int _postsPerPage = 10;
  
  final ScrollController _scrollController = ScrollController();
  Timer? _scrollDebounce;
  Timer? _uiUpdateDebounce;
  StreamSubscription<QuerySnapshot>? _postsSubscription;
  StreamSubscription<DocumentSnapshot>? _userSubscription;
  
  @override
  bool get wantKeepAlive => true;
  
  @override
  void initState() {
    super.initState();
    _initializeData();
    _scrollController.addListener(_debouncedScrollListener);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UserDataCache.cleanCache();
    });
    
    _setupRealtimeListeners();
  }
  
  void _setupRealtimeListeners() {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId != null) {
      _userSubscription = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserId)
          .snapshots()
          .listen((userDoc) {
        if (userDoc.exists) {
          final userData = userDoc.data();
          if (userData != null) {
            if (userData['likedPosts'] != null) {
              final likedPosts = Set<String>.from(userData['likedPosts']);
              for (final postId in likedPosts) {
                _updateManager.postLikeState[postId] = true;
              }
            }
            
            if (userData['following'] != null) {
              final following = Set<String>.from(userData['following']);
              for (final userId in following) {
                _updateManager.userFollowState[userId] = true;
              }
            }
            
            _debounceUiUpdate();
          }
        }
      });
    }
    
    _postsSubscription = FirebaseFirestore.instance
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .limit(20)
        .snapshots()
        .listen((snapshot) {
      if (!_isLoading && snapshot.docs.isNotEmpty) {
        final newPosts = snapshot.docs
            .map((doc) => Post.fromFirestore(doc.data(), doc.id))
            .toList();
        
        bool needsUpdate = false;
        
        if (_posts.isEmpty || newPosts.length != _posts.length) {
          needsUpdate = true;
        } else {
          for (int i = 0; i < newPosts.length; i++) {
            if (i >= _posts.length || newPosts[i].id != _posts[i].id) {
              needsUpdate = true;
              break;
            }
          }
        }
        
        if (needsUpdate) {
          setState(() {
            _posts = newPosts;
          });
        }
      }
    });
  }
  
  void _debounceUiUpdate() {
    if (_uiUpdateDebounce?.isActive ?? false) _uiUpdateDebounce!.cancel();
    
    _uiUpdateDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {});
      }
    });
  }
  
  void _debouncedScrollListener() {
    if (_scrollDebounce?.isActive ?? false) _scrollDebounce!.cancel();
    
    _scrollDebounce = Timer(const Duration(milliseconds: 100), () {
      // Load more when user reaches 80% of the scrollable area (instead of nearly at the bottom)
      if (_scrollController.position.pixels >= 
          _scrollController.position.maxScrollExtent * 0.8) {
        _loadMorePosts();
      }
    });
  }
  
  @override
  void dispose() {
    _scrollDebounce?.cancel();
    _uiUpdateDebounce?.cancel();
    _scrollController.dispose();
    _postsSubscription?.cancel();
    _userSubscription?.cancel();
    super.dispose();
  }
  
  Future<void> _initializeData() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      await Future.wait([
        _loadFollowingUsers(),
        _loadLikedPosts(),
      ]);
      
      _currentPage = 0;
      _hasMorePosts = true;
      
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
        final following = Set<String>.from(userData['following'] ?? []);
        for (final userId in following) {
          _updateManager.userFollowState[userId] = true;
        }
      }
    } catch (e) {
      debugPrint("Error loading following users: $e");
    }
  }
  
  Future<void> _loadLikedPosts() async {
    try {
      final likedPosts = await _userService.getLikedPosts();
      for (final postId in likedPosts) {
        _updateManager.postLikeState[postId] = true;
      }
    } catch (e) {
      debugPrint("Error loading liked posts: $e");
    }
  }
  
  Future<void> _loadPosts() async {
    if (_isLoadingMore) return;
    
    try {
      final posts = await _postService.getPosts(
        limit: _postsPerPage,
        startAfterIndex: _currentPage * _postsPerPage,
        offset: 0
      );
      
      if (mounted) {
        setState(() {
          _posts = posts;
          _isLoading = false;
          _hasMorePosts = posts.length >= _postsPerPage;
        });
      }
    } catch (e) {
      debugPrint("Error loading posts: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("حدث خطأ أثناء تحميل المنشورات"))
        );
      }
    }
  }
  
  Future<void> _loadMorePosts() async {
    if (_isLoadingMore || !_hasMorePosts) return;
    
    setState(() {
      _isLoadingMore = true;
    });
    
    try {
      final nextPage = _currentPage + 1;
      final morePosts = await _postService.getPosts(
        limit: _postsPerPage,
        startAfterIndex: nextPage * _postsPerPage,
        offset: 0
      );
      
      if (mounted) {
        setState(() {
          if (morePosts.isEmpty) {
            _hasMorePosts = false;
          } else {
            _posts.addAll(morePosts);
            _currentPage = nextPage;
            _hasMorePosts = morePosts.length >= _postsPerPage;
          }
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading more posts: $e");
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }
  
  Future<void> _toggleLikePost(Post post) async {
    final currentLikeState = _updateManager.isPostLiked(post.id);
    
    _updateManager.togglePostLike(
      post.id, 
      currentLikeState,
      () => _postService.toggleLikePost(post, currentLikeState)
    );
    
    _debounceUiUpdate();
  }
  
  Future<void> _toggleFollowUser(String userId) async {
    final currentFollowState = _updateManager.isUserFollowed(userId);
    
    _updateManager.toggleUserFollow(
      userId,
      currentFollowState,
      () => _userService.toggleFollowUser(userId)
    );
    
    _debounceUiUpdate();
  }
  
  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _currentPage = 0;
      _hasMorePosts = true;
      _posts = [];
    });
    
    await _initializeData();
  }

  void _navigateToCreatePost() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CreatePostPage(),
      ),
    );
    
    if (result != null) {
      // Post was created, refresh the feed
      _refresh();
    }
  }
  
  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => const Center(
                  child: CircularProgressIndicator(),
                ),
              );
              
              Future.microtask(() async {
                SharedPreferences prefs = await SharedPreferences.getInstance();
                await prefs.remove('is_logged_in');
                await prefs.remove('user_email');
                
                await _userService.logout();
                UserDataCache.clearCache();
                
                if (!mounted) return;
                
                Navigator.pop(context);
                
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                  (Route<dynamic> route) => false,
                );
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('تسجيل الخروج', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  
  void _navigateToMessaging() {
    Navigator.pop(context);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );
    
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      
      Navigator.pop(context);
      
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const MessagingPage(),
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
      shape: const RoundedRectangleBorder(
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
            FutureBuilder<Map<String, dynamic>?>(
              future: UserDataCache.getUserData(userId),
              builder: (context, snapshot) {
                String username = 'Loading...';
                String userType = widget.userType;
                String? profileImageUrl;
                
                if (snapshot.hasData && snapshot.data != null) {
                  Map<String, dynamic>? userData = snapshot.data!;
                  username = userData['username'] ?? 'User';
                  userType = userData['userType'] ?? userData['role'] ?? widget.userType;
                  profileImageUrl = userData['profileImageUrl'];
                }
                
                String arabicUserType = StringHelper.getUserTypeInArabic(userType);
                
                return RepaintBoundary(
                  child: Container(
                    padding: const EdgeInsets.only(top: 50, bottom: 25),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [primaryColor, primaryColor.withOpacity(0.8)],
                      ),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    width: double.infinity,
                    child: Column(
                      children: [
                        Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: const [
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
                                  memCacheWidth: 220,
                                  memCacheHeight: 220,
                                  placeholder: (context, url) => Container(
                                    color: primaryColor,
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) => Center(
                                    child: Text(
                                      username.isNotEmpty ? username[0].toUpperCase() : "U",
                                      style: const TextStyle(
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
                                    style: const TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          username,
                          style: const TextStyle(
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
                        const SizedBox(height: 6),
                        Text(
                          userEmail,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.5),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            arabicUserType,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            
           Expanded(
  child: ListView(
    padding: const EdgeInsets.symmetric(vertical: 10),
    physics: const AlwaysScrollableScrollPhysics(
      parent: BouncingScrollPhysics(),
    ),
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
                isCurrentUser: true, 
                initialPostId: '',
              ),
            ),
          );
        },
        isDarkMode: isDarkMode,
        primaryColor: primaryColor,
      ),
      
      _buildMenuItem(
        icon: Icons.calendar_today_rounded,
        title: 'الاستشارات',
        onTap: () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ConsultationsScreen()),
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
            MaterialPageRoute(builder: (context) => const SettingsPage()),
          );
        },
        isDarkMode: isDarkMode,
        primaryColor: primaryColor,
      ),
    ],
  ),
),
            
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _logout,
                  borderRadius: BorderRadius.circular(15),
                  child: const Padding(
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
            const SizedBox(height: 10),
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
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        boxShadow: [
          BoxShadow(
            color: isDarkMode ? Colors.black12 : Colors.grey.withOpacity(0.2), 
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: isDarkMode ? Colors.white : Colors.grey[800],
                  ),
                ),
                const Spacer(),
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
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
        ),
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
           const SizedBox(height: 16),
           Text(
             'لا توجد منشورات حتى الآن',
             style: TextStyle(
               fontSize: 18,
               color: secondaryTextColor,
               fontWeight: FontWeight.bold,
             ),
           ),
           const SizedBox(height: 8),
           Text(
             'كن أول من يضيف منشورًا جديدًا!',
             style: TextStyle(
               fontSize: 16,
               color: secondaryTextColor,
             ),
           ),
           const SizedBox(height: 24),
           ElevatedButton(
             onPressed: _navigateToCreatePost,
             style: ElevatedButton.styleFrom(
               backgroundColor: primaryColor,
               padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
               shape: RoundedRectangleBorder(
                 borderRadius: BorderRadius.circular(8),
               ),
             ),
             child: const Row(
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
   
   return CustomScrollView(
     controller: _scrollController,
     physics: const AlwaysScrollableScrollPhysics(
       parent: BouncingScrollPhysics(),
     ),
     slivers: [
       SliverPadding(
         padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
         sliver: SliverList(
           delegate: SliverChildBuilderDelegate(
             (context, index) {
               // Early loading trigger - load more when reaching 75% of loaded posts
               if (index >= (_posts.length * 0.75).floor() && !_isLoadingMore && _hasMorePosts) {
                 WidgetsBinding.instance.addPostFrameCallback((_) {
                   _loadMorePosts();
                 });
               }
               
               if (index >= _posts.length) {
                 // Show loading indicator at the bottom
                 return Padding(
                   padding: const EdgeInsets.symmetric(vertical: 16.0),
                   child: Center(
                     child: CircularProgressIndicator(
                       valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                     ),
                   ),
                 );
               }
               
               final post = _posts[index];
               final isLiked = _updateManager.isPostLiked(post.id);
               final isFollowing = _updateManager.isUserFollowed(post.userId);
               final isLikePending = _updateManager.isLikePending(post.id);
               final isFollowPending = _updateManager.isFollowPending(post.userId);
               
               return RepaintBoundary(
                 child: Padding(
                   padding: const EdgeInsets.only(bottom: 8),
                   child: OptimisticPostCard(
                     post: post,
                     isLiked: isLiked,
                     isFollowing: isFollowing,
                     isLikePending: isLikePending,
                     isFollowPending: isFollowPending,
                     onLikePressed: () => _toggleLikePost(post),
                     onFollowPressed: () => _toggleFollowUser(post.userId),
                     updateManager: _updateManager,
                   ),
                 ),
               );
             },
             childCount: _posts.length + (_isLoadingMore ? 1 : 0),
           ),
         ),
       ),
       
       // Add a sliver that triggers loading when visible
       if (_hasMorePosts && !_isLoadingMore)
         SliverToBoxAdapter(
           child: Container(
             height: 100,
             child: Center(
               child: ElevatedButton(
                 onPressed: _loadMorePosts,
                 style: ElevatedButton.styleFrom(
                   backgroundColor: primaryColor,
                   shape: RoundedRectangleBorder(
                     borderRadius: BorderRadius.circular(20),
                   ),
                 ),
                 child: const Text(
                   'تحميل المزيد',
                   style: TextStyle(color: Colors.white),
                 ),
               ),
             ),
           ),
         ),
       
       // Bottom padding
       const SliverToBoxAdapter(
         child: SizedBox(height: 100),
       ),
     ],
   );
 }
 
 @override
 Widget build(BuildContext context) {
   super.build(context);
   
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
     
   return Scaffold(
     backgroundColor: backgroundColor,
     appBar: AppBar(
       elevation: 0,
       backgroundColor: primaryColor,
       title: const Row(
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
         Padding(
           padding: const EdgeInsets.symmetric(horizontal: 8.0),
           child: NotificationBadge(
             onTap: () {
               Navigator.push(
                 context,
                 MaterialPageRoute(
                   builder: (context) => NotificationsScreen(),
                 ),
               );
             },
             child: const Icon(Icons.notifications, color: Colors.white),
           ),
         ),
         IconButton(
           icon: const Icon(Icons.search, color: Colors.white),
           onPressed: () {
             Navigator.push(
               context, 
               MaterialPageRoute(builder: (context) => UserSearchPage()),
             );
           },
         ),
         IconButton(
           icon: const Icon(Icons.refresh, color: Colors.white),
           onPressed: _refresh,
         ),
       ],
     ),
     drawer: _buildDrawer(),
     body: RefreshIndicator(
       onRefresh: _refresh,
       color: primaryColor,
       child: _buildPostList(),
     ),
     floatingActionButton: FloatingActionButton(
       onPressed: _navigateToCreatePost,
       child: const Icon(Icons.add, color: Colors.white),
       backgroundColor: primaryColor,
       elevation: 6,
     ),
   );
 }
}

// Optimistic post card widget
class OptimisticPostCard extends StatelessWidget {
 final Post post;
 final bool isLiked;
 final bool isFollowing;
 final bool isLikePending;
 final bool isFollowPending;
 final VoidCallback onLikePressed;
 final VoidCallback onFollowPressed;
 final OptimisticUpdateManager updateManager;
 
 const OptimisticPostCard({
   Key? key,
   required this.post,
   required this.isLiked,
   required this.isFollowing,
   required this.isLikePending,
   required this.isFollowPending,
   required this.onLikePressed,
   required this.onFollowPressed,
   required this.updateManager,
 }) : super(key: key);
 
 @override
 Widget build(BuildContext context) {
   final ratingState = updateManager.getPostRating(post.id);
   
   final optimisticPost = Post(
     id: post.id,
     username: post.username,
     content: post.content,
     reactions: Map<String, int>.from(post.reactions),
     userType: post.userType,
     userId: post.userId,
     imageUrl: post.imageUrl,
     isBold: post.isBold,
     isItalic: post.isItalic,
     userProfileImage: post.userProfileImage,
     createdAt: post.createdAt,
     commentCount: post.commentCount,
     rating: ratingState?['rating'] ?? post.rating,
     ratingCount: ratingState?['ratingCount'] ?? post.ratingCount,
     userRating: ratingState?['userRating'] ?? post.userRating,
     hasUserCommented: post.hasUserCommented,
     comments: post.comments,
     attachments: post.attachments,
   );
   
   return PostCard(
     post: optimisticPost,
     isLiked: isLiked,
     isFollowing: isFollowing,
     onPostUpdated: () {},
     onLikePressed: onLikePressed,
     onFollowPressed: onFollowPressed,
     likePending: isLikePending,
     followPending: isFollowPending,
   );
 }
}