import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Add this import
import 'dart:convert'; // Add this for JSON encoding/decoding

// Move the enum to the top level
enum SearchType { users, posts }

class UserSearchPage extends StatefulWidget {
  const UserSearchPage({Key? key}) : super(key: key);

  @override
  _UserSearchPageState createState() => _UserSearchPageState();
}

// Add TickerProviderStateMixin to the class
class _UserSearchPageState extends State<UserSearchPage> 
    with AutomaticKeepAliveClientMixin<UserSearchPage>, TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Search results for users and posts
  List<Map<String, dynamic>> _userSearchResults = [];
  List<Map<String, dynamic>> _postSearchResults = [];
  
  // Recent searches history
  List<Map<String, dynamic>> _recentUserSearches = [];
  List<Map<String, dynamic>> _recentPostSearches = [];
  
  bool _isSearching = false;
  String _lastSearchTerm = '';
  
  // Tab controller for switching between users and posts
  late TabController _tabController;
  
  // Use the top-level enum
  SearchType _currentSearchType = SearchType.users;

  @override
  bool get wantKeepAlive => true; // Keep the state alive

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChange);
    _searchController.addListener(_onSearchChanged);
    
    // Load recent searches from shared preferences
    _loadRecentSearches();
  }

  // Load recent searches from shared preferences
  Future<void> _loadRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = _auth.currentUser?.uid;
      
      if (userId != null) {
        // Load user searches
        final userSearchesJson = prefs.getString('user_searches_$userId');
        if (userSearchesJson != null) {
          final List<dynamic> decoded = json.decode(userSearchesJson);
          setState(() {
            _recentUserSearches = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
          });
        }
        
        // Load post searches
        final postSearchesJson = prefs.getString('post_searches_$userId');
        if (postSearchesJson != null) {
          final List<dynamic> decoded = json.decode(postSearchesJson);
          setState(() {
            _recentPostSearches = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
          });
        }
        
        // Load the last search results
        final userResultsJson = prefs.getString('user_results_$userId');
        if (userResultsJson != null) {
          final List<dynamic> decoded = json.decode(userResultsJson);
          setState(() {
            _userSearchResults = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
          });
        }
        
        final postResultsJson = prefs.getString('post_results_$userId');
        if (postResultsJson != null) {
          final List<dynamic> decoded = json.decode(postResultsJson);
          setState(() {
            _postSearchResults = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
          });
        }
        
        // Load the last search term
        final lastTerm = prefs.getString('last_search_term_$userId');
        if (lastTerm != null) {
          setState(() {
            _lastSearchTerm = lastTerm;
            _searchController.text = lastTerm;
          });
        }
        
        // Load the last tab index
        final lastTabIndex = prefs.getInt('last_tab_index_$userId');
        if (lastTabIndex != null) {
          setState(() {
            _tabController.index = lastTabIndex;
            _currentSearchType = lastTabIndex == 0 ? SearchType.users : SearchType.posts;
          });
        }
      }
    } catch (e) {
      print('Error loading recent searches: $e');
    }
  }

  // Save recent searches to shared preferences
  Future<void> _saveRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = _auth.currentUser?.uid;
      
      if (userId != null) {
        // Save user searches
        final userSearchesJson = json.encode(_recentUserSearches);
        await prefs.setString('user_searches_$userId', userSearchesJson);
        
        // Save post searches
        final postSearchesJson = json.encode(_recentPostSearches);
        await prefs.setString('post_searches_$userId', postSearchesJson);
        
        // Save current search results
        final userResultsJson = json.encode(_userSearchResults);
        await prefs.setString('user_results_$userId', userResultsJson);
        
        final postResultsJson = json.encode(_postSearchResults);
        await prefs.setString('post_results_$userId', postResultsJson);
        
        // Save last search term
        await prefs.setString('last_search_term_$userId', _lastSearchTerm);
        
        // Save last tab index
        await prefs.setInt('last_tab_index_$userId', _tabController.index);
      }
    } catch (e) {
      print('Error saving recent searches: $e');
    }
  }

  void _handleTabChange() {
    setState(() {
      _currentSearchType = _tabController.index == 0 ? SearchType.users : SearchType.posts;
      
      // Re-perform search with current term if not empty
      if (_searchController.text.isNotEmpty) {
        _performSearch(_searchController.text);
      }
    });
    
    // Save the current state when tab changes
    _saveRecentSearches();
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final searchTerm = _searchController.text.trim();
    if (searchTerm.isEmpty) {
      setState(() {
        _userSearchResults = [];
        _postSearchResults = [];
        _isSearching = false;
        _lastSearchTerm = '';
      });
      
      // Save the cleared state
      _saveRecentSearches();
      return;
    }

    // Only perform search if the term has changed
    if (searchTerm != _lastSearchTerm) {
      setState(() {
        _isSearching = true;
        _lastSearchTerm = searchTerm;
      });
      _performSearch(searchTerm);
    }
  }

  Future<void> _performSearch(String searchTerm) async {
    if (searchTerm.length < 2) return; // Only search if at least 2 characters
    
    try {
      if (_currentSearchType == SearchType.users) {
        await _searchUsers(searchTerm);
      } else {
        await _searchPosts(searchTerm);
      }
      
      // Save search results after each search
      _saveRecentSearches();
    } catch (e) {
      print('Error performing search: $e');
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _searchUsers(String searchTerm) async {
    try {
      // Search by username
      final usernameQuery = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: searchTerm)
          .where('username', isLessThanOrEqualTo: searchTerm + '\uf8ff')
          .get();
      
      // Search by name
      final nameQuery = await _firestore
          .collection('users')
          .where('name', isGreaterThanOrEqualTo: searchTerm)
          .where('name', isLessThanOrEqualTo: searchTerm + '\uf8ff')
          .get();

      // Combine results and remove duplicates
      final Set<String> userIds = {};
      final List<Map<String, dynamic>> results = [];
      
      for (var doc in usernameQuery.docs) {
        if (!userIds.contains(doc.id)) {
          userIds.add(doc.id);
          results.add({
            'id': doc.id,
            'username': doc.data()['username'] ?? '',
            'name': doc.data()['name'] ?? '',
            'userType': doc.data()['userType'] ?? 'user',
            'profileImageUrl': doc.data()['profileImageUrl'] ?? '',
          });
        }
      }
      
      for (var doc in nameQuery.docs) {
        if (!userIds.contains(doc.id)) {
          userIds.add(doc.id);
          results.add({
            'id': doc.id,
            'username': doc.data()['username'] ?? '',
            'name': doc.data()['name'] ?? '',
            'userType': doc.data()['userType'] ?? 'user',
            'profileImageUrl': doc.data()['profileImageUrl'] ?? '',
          });
        }
      }

      // Filter out current user
      final currentUserId = _auth.currentUser?.uid;
      results.removeWhere((user) => user['id'] == currentUserId);

      if (mounted) {
        setState(() {
          _userSearchResults = results;
          _isSearching = false;
          
          // Add to recent searches if not already there and if results are not empty
          if (results.isNotEmpty) {
            // Use a separate list for recent search items to avoid duplicating the entire list
            final recentItems = results.take(3).toList(); // Only save top 3 results as recent
            
            for (var user in recentItems) {
              if (!_recentUserSearches.any((element) => element['id'] == user['id'])) {
                _recentUserSearches.add(user);
              }
            }
            
            // Limit recent searches to 10
            if (_recentUserSearches.length > 10) {
              _recentUserSearches = _recentUserSearches.sublist(0, 10);
            }
          }
        });
        
        // Save the updated state
        _saveRecentSearches();
      }
    } catch (e) {
      print('Error searching users: $e');
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _searchPosts(String searchTerm) async {
    try {
      // Search posts by content
      final postsQuery = await _firestore
          .collection('posts')
          .where('content', isGreaterThanOrEqualTo: searchTerm)
          .where('content', isLessThanOrEqualTo: searchTerm + '\uf8ff')
          .limit(20) // Limit to 20 posts for performance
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
          print('Error fetching user for post: $e');
        }
        
        // Convert Timestamp to JSON-serializable format
        var createdAt = postData['createdAt'];
        String? formattedCreatedAt;
        
        if (createdAt != null && createdAt is Timestamp) {
          // Convert Timestamp to ISO string for storage
          formattedCreatedAt = createdAt.toDate().toIso8601String();
        }
        
        // Safely extract data from the post
        Map<String, dynamic> postInfo = {
          'id': doc.id,
          'content': postData['content'] ?? '',
          'userId': userId,
          'hasImage': postData['imageUrl'] != null && postData['imageUrl'].toString().isNotEmpty,
          'imageUrl': postData['imageUrl'] ?? '',
          'createdAt': formattedCreatedAt,
          'username': userDoc?.data() != null 
              ? (userDoc!.data() as Map<String, dynamic>)['username'] ?? 'Unknown User'
              : 'Unknown User',
          'profileImageUrl': userDoc?.data() != null 
              ? (userDoc!.data() as Map<String, dynamic>)['profileImageUrl'] ?? ''
              : '',
        };
        
        results.add(postInfo);
      }

      if (mounted) {
        setState(() {
          _postSearchResults = results;
          _isSearching = false;
          
          // Add to recent searches if not already there and if results are not empty
          if (results.isNotEmpty) {
            // Use a separate list for recent search items to avoid duplicating the entire list
            final recentItems = results.take(3).toList(); // Only save top 3 results as recent
            
            for (var post in recentItems) {
              if (!_recentPostSearches.any((element) => element['id'] == post['id'])) {
                _recentPostSearches.add(post);
              }
            }
            
            // Limit recent searches to 10
            if (_recentPostSearches.length > 10) {
              _recentPostSearches = _recentPostSearches.sublist(0, 10);
            }
          }
        });
        
        // Save the updated state
        _saveRecentSearches();
      }
    } catch (e) {
      print('Error searching posts: $e');
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Widget _buildUserList(List<Map<String, dynamic>> users) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    if (users.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'لا توجد نتائج للبحث',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: users.length,
      padding: EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final user = users[index];
        return Card(
          margin: EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.all(12),
            leading: CircleAvatar(
              backgroundColor: primaryColor,
              backgroundImage: user['profileImageUrl'] != null && user['profileImageUrl'].isNotEmpty
                  ? NetworkImage(user['profileImageUrl'])
                  : null,
              child: user['profileImageUrl'] == null || user['profileImageUrl'].isEmpty
                  ? Text(
                      user['username'] != null && user['username'].isNotEmpty
                          ? user['username'][0].toUpperCase()
                          : "U",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            title: Text(
              user['username'] ?? '',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            subtitle: Text(
              user['userType'] ?? 'user',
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
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => UserProfilePage(
                    userId: user['id'],
                    isCurrentUser: false, 
                    initialPostId: null,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildPostList(List<Map<String, dynamic>> posts) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    if (posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'لا توجد منشورات تطابق البحث',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: posts.length,
      padding: EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final post = posts[index];
        
        // Convert stored ISO date string back to DateTime if needed
        DateTime? createdDate;
        if (post['createdAt'] != null && post['createdAt'] is String) {
          try {
            createdDate = DateTime.parse(post['createdAt']);
          } catch (e) {
            print('Error parsing date: $e');
          }
        } else if (post['createdAt'] is Timestamp) {
          createdDate = (post['createdAt'] as Timestamp).toDate();
        }
        
        return Card(
          margin: EdgeInsets.only(bottom: 12),
          elevation: 2,
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User info row
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: primaryColor,
                      backgroundImage: post['profileImageUrl'] != null && post['profileImageUrl'].isNotEmpty
                          ? NetworkImage(post['profileImageUrl'])
                          : null,
                      child: post['profileImageUrl'] == null || post['profileImageUrl'].isEmpty
                          ? Text(
                              post['username'] != null && post['username'].isNotEmpty
                                  ? post['username'][0].toUpperCase()
                                  : "U",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post['username'] ?? 'Unknown User',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          if (createdDate != null)
                            Text(
                              _formatDateTime(createdDate),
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
                SizedBox(height: 12),
                
                // Post content
                Text(
                  post['content'] ?? '',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                  ),
                ),
                
                // Post image if available
                if (post['hasImage'] == true && post['imageUrl'] != null && post['imageUrl'].toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        post['imageUrl'],
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: 200,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            height: 200,
                            width: double.infinity,
                            color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                            child: Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded / 
                                      loadingProgress.expectedTotalBytes!
                                    : null,
                                color: primaryColor,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 100,
                            width: double.infinity,
                            color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                            child: Center(
                              child: Icon(
                                Icons.error_outline,
                                color: Colors.red,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                
                SizedBox(height: 12),
                
                // View post button
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      // Navigate to post detail or user profile
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => UserProfilePage(
                            userId: post['userId'],
                            isCurrentUser: false,
                            initialPostId: post['id'], // Pass post ID to scroll to this post
                          ),
                        ),
                      );
                    },
                    child: Text(
                      'عرض المنشور',
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Helper method to format DateTime properly
  String _formatDateTime(DateTime? date) {
    if (date == null) return '';
    
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays > 7) {
      return '${date.year}/${date.month}/${date.day}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} يوم مضى';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ساعة مضت';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} دقيقة مضت';
    } else {
      return 'الآن';
    }
  }

  // Modified to handle Timestamp or String format
  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return '';
    
    DateTime date;
    if (timestamp is Timestamp) {
      date = timestamp.toDate();
    } else if (timestamp is String) {
      try {
        date = DateTime.parse(timestamp);
      } catch (e) {
        print('Error parsing timestamp string: $e');
        return '';
      }
    } else {
      return '';
    }
    
    return _formatDateTime(date);
  }

  Widget _buildEmptySearchState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search,
            size: 80,
            color: Colors.grey,
          ),
          SizedBox(height: 16),
          Text(
            _currentSearchType == SearchType.users 
                ? 'ابحث عن مستخدمين'
                : 'ابحث عن منشورات',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSearches() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    final recentSearches = _currentSearchType == SearchType.users 
        ? _recentUserSearches 
        : _recentPostSearches;
    
    if (recentSearches.isEmpty) {
      return _buildEmptySearchState();
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'عمليات البحث الأخيرة',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              if (recentSearches.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_currentSearchType == SearchType.users) {
                        _recentUserSearches = [];
                      } else {
                        _recentPostSearches = [];
                      }
                    });
                    // Save the cleared state
                    _saveRecentSearches();
                  },
                  child: Text(
                    'مسح',
                    style: TextStyle(
                      color: primaryColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _currentSearchType == SearchType.users
              ? _buildUserList(recentSearches)
              : _buildPostList(recentSearches),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text(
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
            tabs: [
              Tab(
                icon: Icon(Icons.person),
                text: 'المستخدمين',
              ),
              Tab(
                icon: Icon(Icons.article),
                text: 'المنشورات',
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Search bar
            Container(
              padding: EdgeInsets.all(16),
              color: primaryColor,
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: _currentSearchType == SearchType.users
                      ? 'ابحث عن مستخدم...'
                      : 'ابحث عن منشور...',
                  hintStyle: TextStyle(color: Colors.white70),
                  prefixIcon: Icon(Icons.search, color: Colors.white),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: Colors.white),
                          onPressed: () {
                            _searchController.clear();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white24,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 20),
                ),
                textDirection: TextDirection.rtl,
              ),
            ),
            
            // Search results or recent searches
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Users tab
                  _isSearching
                      ? Center(
                      child: PlantLoadingIndicator(),
                        )
                      : _searchController.text.isEmpty
                          ? _buildRecentSearches()
                          : _buildUserList(_userSearchResults),
                  
                  // Posts tab
                  _isSearching
                      ? Center(
                          child: PlantLoadingIndicator(),
                        )
                      : _searchController.text.isEmpty
                          ? _buildRecentSearches()
                          : _buildPostList(_postSearchResults),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}