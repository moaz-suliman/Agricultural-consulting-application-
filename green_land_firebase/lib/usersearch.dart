import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';

class UserSearchPage extends StatefulWidget {
  const UserSearchPage({Key? key}) : super(key: key);

  @override
  _UserSearchPageState createState() => _UserSearchPageState();
}

class _UserSearchPageState extends State<UserSearchPage> with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  List<Map<String, dynamic>> _userResults = [];
  List<Map<String, dynamic>> _postResults = [];
  
  bool _isSearching = false;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final searchTerm = _searchController.text.trim();
    
    if (searchTerm.isEmpty) {
      setState(() {
        _userResults = [];
        _postResults = [];
        _isSearching = false;
      });
      return;
    }

    if (searchTerm.length < 2) return;

    setState(() => _isSearching = true);
    _performSearch(searchTerm);
  }

  Future<void> _performSearch(String searchTerm) async {
    try {
      // Search users and posts simultaneously
      await Future.wait([
        _searchUsers(searchTerm),
        _searchPosts(searchTerm),
      ]);
    } catch (e) {
      debugPrint('Error performing search: $e');
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _searchUsers(String searchTerm) async {
    try {
      // Search by username - case insensitive
      final usernameQuery = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: searchTerm.toLowerCase())
          .where('username', isLessThanOrEqualTo: '${searchTerm.toLowerCase()}\uf8ff')
          .limit(20)
          .get();

      // Search by displayName
      final displayNameQuery = await _firestore
          .collection('users')
          .where('displayName', isGreaterThanOrEqualTo: searchTerm)
          .where('displayName', isLessThanOrEqualTo: '$searchTerm\uf8ff')
          .limit(20)
          .get();

      // Combine and deduplicate results
      final Set<String> userIds = {};
      final List<Map<String, dynamic>> results = [];
      
      // Process username results
      for (var doc in usernameQuery.docs) {
        if (!userIds.contains(doc.id)) {
          userIds.add(doc.id);
          final data = doc.data();
          results.add({
            'id': doc.id,
            'username': data['username'] ?? '',
            'displayName': data['displayName'] ?? data['username'] ?? '',
            'userType': data['userType'] ?? '',
            'profileImageUrl': data['profileImageUrl'] ?? '',
          });
        }
      }
      
      // Process displayName results
      for (var doc in displayNameQuery.docs) {
        if (!userIds.contains(doc.id)) {
          userIds.add(doc.id);
          final data = doc.data();
          results.add({
            'id': doc.id,
            'username': data['username'] ?? '',
            'displayName': data['displayName'] ?? data['username'] ?? '',
            'userType': data['userType'] ?? '',
            'profileImageUrl': data['profileImageUrl'] ?? '',
          });
        }
      }

      // Filter out current user
      final currentUserId = _auth.currentUser?.uid;
      results.removeWhere((user) => user['id'] == currentUserId);

      if (mounted) {
        setState(() => _userResults = results);
      }
    } catch (e) {
      debugPrint('Error searching users: $e');
    }
  }

  Future<void> _searchPosts(String searchTerm) async {
    try {
      // Search posts by content
      final postsQuery = await _firestore
          .collection('posts')
          .where('content', isGreaterThanOrEqualTo: searchTerm)
          .where('content', isLessThanOrEqualTo: '$searchTerm\uf8ff')
          .limit(20)
          .get();

      final List<Map<String, dynamic>> results = [];
      
      for (var doc in postsQuery.docs) {
        final postData = doc.data();
        final userId = postData['userId'] ?? '';
        
        // Get user info for this post
        DocumentSnapshot? userDoc;
        try {
          userDoc = await _firestore.collection('users').doc(userId).get();
        } catch (e) {
          debugPrint('Error fetching user for post: $e');
        }
        
        // Prepare post data
        results.add({
          'id': doc.id,
          'content': postData['content'] ?? '',
          'userId': userId,
          'imageUrl': postData['imageUrl'] ?? '',
          'timestamp': postData['timestamp'],
          'username': userDoc?.exists == true 
              ? (userDoc!.data() as Map<String, dynamic>?)?.containsKey('username') == true
                  ? (userDoc.data() as Map<String, dynamic>)['username']
                  : (userDoc.data() as Map<String, dynamic>?)?.containsKey('displayName') == true
                      ? (userDoc.data() as Map<String, dynamic>)['displayName']
                      : 'مستخدم مجهول'
              : 'مستخدم مجهول',
          'profileImageUrl': userDoc?.exists == true 
              ? (userDoc!.data() as Map<String, dynamic>?)?.containsKey('profileImageUrl') == true
                  ? (userDoc.data() as Map<String, dynamic>)['profileImageUrl'] ?? ''
                  : ''
              : '',
        });
      }

      if (mounted) {
        setState(() => _postResults = results);
      }
    } catch (e) {
      debugPrint('Error searching posts: $e');
    }
  }

  Widget _buildUserList() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    if (_userResults.isEmpty) {
      return _buildEmptyState('لا توجد مستخدمين');
    }
    
    return ListView.builder(
      itemCount: _userResults.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final user = _userResults[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: isDarkMode ? Colors.grey[850] : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: CircleAvatar(
              backgroundColor: primaryColor,
              backgroundImage: user['profileImageUrl'].isNotEmpty
                  ? NetworkImage(user['profileImageUrl'])
                  : null,
              child: user['profileImageUrl'].isEmpty
                  ? Text(
                      (user['displayName'] as String).isNotEmpty
                          ? (user['displayName'] as String)[0].toUpperCase()
                          : "U",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            title: Text(
              user['displayName'] ?? user['username'] ?? '',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
            subtitle: Text(
              user['userType'] ?? '',
              style: TextStyle(
                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
              ),
            ),
            trailing: Icon(
              Icons.arrow_forward_ios,
              color: primaryColor,
              size: 16,
            ),
            onTap: () {
              // Navigate to user profile page
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => UserProfilePage(
                    userId: user['id'],
                    initialPostId: '', // Empty string for profile view
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildPostList() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    if (_postResults.isEmpty) {
      return _buildEmptyState('لا توجد منشورات');
    }
    
    return ListView.builder(
      itemCount: _postResults.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final post = _postResults[index];
        
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: isDarkMode ? Colors.grey[850] : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              // Navigate to detailed post page
              try {
                // Create a simple Post object for navigation
                final postForNavigation = Post(
                  id: post['id'],
                  content: post['content'],
                  username: post['username'],
                  userId: post['userId'],
                  userType: '',
                  imageUrl: post['imageUrl'],
                  reactions: {},
                  isBold: false,
                  isItalic: false,
                  userProfileImage: post['profileImageUrl'],
                  createdAt: post['timestamp'],
                  commentCount: 0,
                  rating: 0.0,
                  ratingCount: 0,
                  userRating: null,
                  hasUserCommented: false,
                  comments: [],
                  attachments: [],
                );
                
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DetailedPostPage(
                      post: postForNavigation,
                      isLiked: false,
                      isFollowing: false,
                      onPostUpdated: () {},
                    ),
                  ),
                );
              } catch (e) {
                debugPrint('Error navigating to post: $e');
                // Fallback: navigate to user profile
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => UserProfilePage(
                      userId: post['userId'],
                      initialPostId: post['id'],
                    ),
                  ),
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // User info row
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: primaryColor,
                        backgroundImage: post['profileImageUrl'].isNotEmpty
                            ? NetworkImage(post['profileImageUrl'])
                            : null,
                        child: post['profileImageUrl'].isEmpty
                            ? Text(
                                (post['username'] as String).isNotEmpty
                                    ? (post['username'] as String)[0].toUpperCase()
                                    : "U",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post['username'] ?? 'مستخدم مجهول',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isDarkMode ? Colors.white : Colors.black87,
                              ),
                            ),
                            Text(
                              _formatTimestamp(post['timestamp']),
                              style: TextStyle(
                                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // Post content
                  Text(
                    post['content'] ?? '',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white : Colors.black87,
                      fontSize: 16,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  
                  // Post image if available
                  if (post['imageUrl'].isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          post['imageUrl'],
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: 150,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Container(
                              height: 150,
                              color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 150,
                              color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                              child: const Center(
                                child: Icon(Icons.error_outline, color: Colors.red),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 80,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            _searchController.text.isEmpty ? 'ابدأ في البحث...' : message,
            style: const TextStyle(
              fontSize: 18,
              color: Colors.grey,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return '';
    
    DateTime dateTime;
    if (timestamp is Timestamp) {
      dateTime = timestamp.toDate();
    } else {
      return '';
    }
    
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays} ${difference.inDays == 1 ? 'يوم' : 'أيام'} مضت';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${difference.inHours == 1 ? 'ساعة' : 'ساعات'} مضت';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} ${difference.inMinutes == 1 ? 'دقيقة' : 'دقائق'} مضت';
    } else {
      return 'الآن';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[100],
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: const Text(
            'البحث',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          centerTitle: true,
          elevation: 0,
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            tabs: const [
              Tab(icon: Icon(Icons.person), text: 'المستخدمين'),
              Tab(icon: Icon(Icons.article), text: 'المنشورات'),
            ],
          ),
        ),
        body: Column(
          children: [
            // Search bar
            Container(
              padding: const EdgeInsets.all(16),
              color: primaryColor,
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'ابحث هنا...',
                  hintStyle: const TextStyle(color: Colors.white70),
                  prefixIcon: const Icon(Icons.search, color: Colors.white),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.white),
                          onPressed: () => _searchController.clear(),
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white24,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 20),
                ),
                textDirection: TextDirection.rtl,
              ),
            ),
            
            // Search results
            Expanded(
              child: _isSearching
                  ? Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildUserList(),
                        _buildPostList(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}