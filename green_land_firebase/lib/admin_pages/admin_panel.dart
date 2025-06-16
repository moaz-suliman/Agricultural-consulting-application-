import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/all_consultation_things/consultatoin_chat_screen.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdvancedAdminPanel extends StatefulWidget {
  const AdvancedAdminPanel({Key? key}) : super(key: key);

  @override
  State<AdvancedAdminPanel> createState() => _AdvancedAdminPanelState();
}

class _AdvancedAdminPanelState extends State<AdvancedAdminPanel> 
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  // Search controllers
  final TextEditingController _userSearchController = TextEditingController();
  final TextEditingController _contentSearchController = TextEditingController();
  
  // Filters
  String _userTypeFilter = 'الكل';
  String _userStatusFilter = 'الكل';
  String _contentTypeFilter = 'الكل';
  String _contentStatusFilter = 'الكل';
  
  // Search queries
  String _userSearchQuery = '';
  String _contentSearchQuery = '';
  
  // Cache for user data
  final Map<String, Map<String, dynamic>> _userCache = {};
  
  // Stats
  int _totalUsers = 0;
  int _activeUsers = 0;
  int _totalPosts = 0;
  int _totalConsultations = 0;

  // Current admin info
  String? _currentAdminId;
  List<String> _adminEmails = [
    'admin@greenland.com',
    'admin@example.com',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _currentAdminId = FirebaseAuth.instance.currentUser?.uid;
    _loadStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _userSearchController.dispose();
    _contentSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      // Load user stats (excluding admins)
      final usersQuery = FirebaseFirestore.instance.collection('users');
      final usersSnapshot = await usersQuery.get();
      
      int totalUsers = 0;
      int activeUsers = 0;
      
      for (var doc in usersSnapshot.docs) {
        final data = doc.data();
        // Skip admin users and current user
        if (_isAdmin(data, doc.id)) continue;
        
        totalUsers++;
        if (data['isVerified'] == true) {
          activeUsers++;
        }
      }
      
      setState(() {
        _totalUsers = totalUsers;
        _activeUsers = activeUsers;
      });

      // Load content stats
      final postsSnapshot = await FirebaseFirestore.instance
          .collection('posts')
          .get();
      
      final consultationsSnapshot = await FirebaseFirestore.instance
          .collection('consultations')
          .get();
      
      setState(() {
        _totalPosts = postsSnapshot.docs.length;
        _totalConsultations = consultationsSnapshot.docs.length;
      });
    } catch (e) {
      debugPrint('Error loading stats: $e');
    }
  }

  // Check if user is admin (to exclude from lists)
  bool _isAdmin(Map<String, dynamic> userData, String userId) {
    // Check by current user ID
    if (userId == _currentAdminId) return true;
    
    // Check by email
    final email = userData['email']?.toLowerCase();
    if (email != null && _adminEmails.contains(email)) return true;
    
    // Check by admin flags
    if (userData['isAdmin'] == true) return true;
    if (userData['userType'] == 'admin') return true;
    
    return false;
  }

  // Logout function
  Future<void> _logout() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              
              // Show loading
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => const Center(
                  child: CircularProgressIndicator(),
                ),
              );
              
              try {
                // Clear login state
                SharedPreferences prefs = await SharedPreferences.getInstance();
                await prefs.remove('is_logged_in');
                await prefs.remove('user_email');
                
                // Sign out from Firebase
                await FirebaseAuth.instance.signOut();
                
                if (!mounted) return;
                
                // Close loading dialog
                Navigator.pop(context);
                
                // Navigate to login page
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                  (route) => false,
                );
              } catch (e) {
                if (!mounted) return;
                Navigator.pop(context); // Close loading dialog
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('خطأ في تسجيل الخروج: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('تسجيل الخروج', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'لوحة تحكم مدير جرين لاند',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
        actions: [
          // Logout button in AppBar
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _logout,
            tooltip: 'تسجيل الخروج',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: const [
            Tab(
              icon: Icon(Icons.dashboard_rounded),
              text: 'لوحة التحكم',
            ),
            Tab(
              icon: Icon(Icons.people_rounded),
              text: 'المستخدمين',
            ),
            Tab(
              icon: Icon(Icons.content_paste_rounded),
              text: 'المحتوى',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDashboardTab(),
          _buildUsersTab(),
          _buildContentTab(),
        ],
      ),
    );
  }

  // Dashboard Tab
  Widget _buildDashboardTab() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'نظرة عامة على لوحة التحكم',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).primaryColor,
            ),
          ),
          const SizedBox(height: 20),
          
          // Statistics Cards
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            children: [
              _buildStatCard(
                'إجمالي المستخدمين',
                _totalUsers.toString(),
                Icons.people_rounded,
                Colors.blue,
                isDarkMode,
              ),
              _buildStatCard(
                'المستخدمين النشطين',
                _activeUsers.toString(),
                Icons.verified_user_rounded,
                Colors.green,
                isDarkMode,
              ),
              _buildStatCard(
                'إجمالي المنشورات',
                _totalPosts.toString(),
                Icons.post_add_rounded,
                Colors.orange,
                isDarkMode,
              ),
              _buildStatCard(
                'الاستشارات',
                _totalConsultations.toString(),
                Icons.support_agent_rounded,
                Colors.purple,
                isDarkMode,
              ),
            ],
          ),
          
          const SizedBox(height: 30),
          
          // Recent Activity Section
          Card(
            elevation: 2,
            color: isDarkMode ? Colors.grey[850] : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'النشاط الأخير',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildRecentActivity(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    bool isDarkMode,
  ) {
    return Card(
      elevation: 3,
      color: isDarkMode ? Colors.grey[850] : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  color: color,
                  size: 30,
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                color: isDarkMode ? Colors.white70 : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('posts')
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('posts')
                .limit(5)
                .snapshots(),
            builder: (context, snapshot2) {
              if (snapshot2.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot2.hasData || snapshot2.data!.docs.isEmpty) {
                return const Text('لا يوجد نشاط حديث');
              }

              return _buildActivityList(snapshot2.data!.docs);
            },
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Text('لا يوجد نشاط حديث');
        }

        return _buildActivityList(snapshot.data!.docs);
      },
    );
  }

Widget _buildActivityList(List<QueryDocumentSnapshot> docs) {
    return Column(
      children: docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Theme.of(context).primaryColor,
            child: const Icon(Icons.post_add, color: Colors.white),
          ),
          title: Text(
            'منشور جديد تم إنشاؤه',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          subtitle: Text(
            'بواسطة: ${data['username'] ?? data['authorName'] ?? 'مجهول'}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          trailing: Text(
            _formatTimestamp(data['timestamp'] ?? data['createdAt']),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          onTap: () async {
            // Create Post object from document data
            try {
              final post = Post.fromFirestore(data, doc.id);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DetailedPostPage(
                    post: post,
                    isLiked: false, // You can implement proper like checking if needed
                    isFollowing: false, // You can implement proper follow checking if needed
                    onPostUpdated: () {
                      // Refresh the stats or any other action needed
                      _loadStats();
                    },
                  ),
                ),
              );
            } catch (e) {
              debugPrint('Error creating post from data: $e');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('خطأ في تحميل تفاصيل المنشور'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          },
        );
      }).toList(),
    );
  }

  // Users Management Tab
  Widget _buildUsersTab() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: isDarkMode ? Colors.grey[850] : Colors.white,
          child: Column(
            children: [
              TextField(
                controller: _userSearchController,
                decoration: InputDecoration(
                  hintText: 'البحث عن المستخدمين...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                ),
                onChanged: (value) {
                  setState(() {
                    _userSearchQuery = value.toLowerCase();
                  });
                },
              ),
              
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'نوع المستخدم',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                      ),
                      value: _userTypeFilter,
                      items: const [
                        DropdownMenuItem(value: 'الكل', child: Text('جميع الأنواع')),
                        DropdownMenuItem(value: 'مزارع', child: Text('مزارعين')),
                        DropdownMenuItem(value: 'مهندس زراعي', child: Text('مهندسين زراعيين')),
                        DropdownMenuItem(value: 'متجر', child: Text('أصحاب متاجر')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _userTypeFilter = value!;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'الحالة',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                      ),
                      value: _userStatusFilter,
                      items: const [
                        DropdownMenuItem(value: 'الكل', child: Text('جميع الحالات')),
                        DropdownMenuItem(value: 'نشط', child: Text('نشط')),
                        DropdownMenuItem(value: 'قيد الانتظار', child: Text('قيد الانتظار')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _userStatusFilter = value!;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        
        Expanded(
          child: _buildUsersList(),
        ),
      ],
    );
  }

  Widget _buildUsersList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _buildUsersQuery(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('لا يوجد مستخدمين'),
              ],
            ),
          );
        }

        var filteredUsers = _filterUsers(snapshot.data!.docs);

        if (filteredUsers.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('لا يوجد مستخدمين يطابقون معايير البحث'),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filteredUsers.length,
          itemBuilder: (context, index) {
            return _buildUserCard(filteredUsers[index]);
          },
        );
      },
    );
  }

  Stream<QuerySnapshot> _buildUsersQuery() {
    Query query = FirebaseFirestore.instance.collection('users');
    
    if (_userTypeFilter != 'الكل') {
      String englishType = _userTypeFilter;
      if (_userTypeFilter == 'مزارعين') englishType = 'مزارع';
      if (_userTypeFilter == 'مهندسين زراعيين') englishType = 'مهندس زراعي';
      if (_userTypeFilter == 'أصحاب متاجر') englishType = 'متجر';
      query = query.where('userType', isEqualTo: englishType);
    }
    
    if (_userStatusFilter != 'الكل') {
      bool isVerified = _userStatusFilter == 'نشط';
      query = query.where('isVerified', isEqualTo: isVerified);
    }
    
    return query.snapshots();
  }

  List<QueryDocumentSnapshot> _filterUsers(List<QueryDocumentSnapshot> users) {
    var filteredUsers = users.where((user) {
      final data = user.data() as Map<String, dynamic>;
      
      // Filter out admins and current user
      if (_isAdmin(data, user.id)) return false;
      
      // Apply search filter
      if (_userSearchQuery.isNotEmpty) {
        final name = (data['displayName'] ?? '').toLowerCase();
        final email = (data['email'] ?? '').toLowerCase();
        final username = (data['username'] ?? '').toLowerCase();
        
        if (!name.contains(_userSearchQuery) && 
            !email.contains(_userSearchQuery) && 
            !username.contains(_userSearchQuery)) {
          return false;
        }
      }
      
      return true;
    }).toList();
    
    return filteredUsers;
  }

  Widget _buildUserCard(QueryDocumentSnapshot user) {
    final userData = user.data() as Map<String, dynamic>;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      color: isDarkMode ? Colors.grey[850] : Colors.white,
      child: InkWell(
        onTap: () {
          // Navigate to user profile page
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => UserProfilePage(
                userId: user.id,
                initialPostId: '',
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: Theme.of(context).primaryColor,
                    child: userData['profileImageUrl'] != null
                      ? ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: userData['profileImageUrl'],
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const CircularProgressIndicator(strokeWidth: 2),
                            errorWidget: (context, url, error) => Text(
                              (userData['displayName'] ?? userData['username'] ?? 'م')[0].toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        )
                      : Text(
                          (userData['displayName'] ?? userData['username'] ?? 'م')[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userData['displayName'] ?? userData['username'] ?? 'بلا اسم',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          userData['email'] ?? 'بلا بريد إلكتروني',
                          style: TextStyle(
                            color: isDarkMode ? Colors.white70 : Colors.grey[600],
                          ),
                        ),
                        Text(
                          userData['userType'] ?? 'نوع غير معروف',
                          style: TextStyle(
                            color: Theme.of(context).primaryColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildStatusChip(userData['isVerified'] == true),
                ],
              ),
              
              const SizedBox(height: 12),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (userData['isVerified'] != true)
                    ElevatedButton.icon(
                      onPressed: () => _approveUser(user.id),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('موافقة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _showUserDetails(user),
                    icon: const Icon(Icons.info, size: 16),
                    label: const Text('التفاصيل'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _deleteUser(user.id, userData['displayName'] ?? userData['username'] ?? 'المستخدم'),
                    icon: const Icon(Icons.delete, size: 16),
                    label: const Text('حذف'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(bool isVerified) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isVerified ? Colors.green[100] : Colors.orange[100],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVerified ? Icons.verified : Icons.pending,
            size: 16,
            color: isVerified ? Colors.green[700] : Colors.orange[700],
          ),
          const SizedBox(width: 4),
          Text(
            isVerified ? 'نشط' : 'قيد الانتظار',
            style: TextStyle(
              color: isVerified ? Colors.green[700] : Colors.orange[700],
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Content Management Tab
  Widget _buildContentTab() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: isDarkMode ? Colors.grey[850] : Colors.white,
          child: Column(
            children: [
              TextField(
                controller: _contentSearchController,
                decoration: InputDecoration(
                  hintText: 'البحث في المحتوى...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                ),
                onChanged: (value) {
                  setState(() {
                    _contentSearchQuery = value.toLowerCase();
                  });
                },
              ),
              
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'نوع المحتوى',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                      ),
                      value: _contentTypeFilter,
                      items: const [
                        DropdownMenuItem(value: 'الكل', child: Text('جميع الأنواع')),
                        DropdownMenuItem(value: 'posts', child: Text('المنشورات')),
                        DropdownMenuItem(value: 'consultations', child: Text('الاستشارات')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _contentTypeFilter = value!;
                          _contentStatusFilter = 'الكل';
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (_contentTypeFilter == 'consultations' || _contentTypeFilter == 'الكل')
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: 'الحالة',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                        ),
                        value: _contentStatusFilter,
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('جميع الحالات')),
                          DropdownMenuItem(value: 'Active', child: Text('نشط')),
                          DropdownMenuItem(value: 'Pending', child: Text('قيد الانتظار')),
                          DropdownMenuItem(value: 'Completed', child: Text('مكتمل')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _contentStatusFilter = value!;
                          });
                        },
                      ),
                    )
                  else
                    const Expanded(child: SizedBox()),
                ],
              ),
            ],
          ),
        ),
        
        Expanded(
          child: _buildContentList(),
        ),
      ],
    );
  }

  Widget _buildContentList() {
    if (_contentTypeFilter == 'الكل') {
      return DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Container(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[850] : Colors.white,
              child: const TabBar(
                tabs: [
                  Tab(text: 'المنشورات'),
                  Tab(text: 'الاستشارات'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildContentTypeList('posts'),
                  _buildContentTypeList('consultations'),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      return _buildContentTypeList(_contentTypeFilter);
    }
  }

  Widget _buildContentTypeList(String type) {
    return StreamBuilder<QuerySnapshot>(
      stream: _buildContentQuery(type),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Error loading $type: ${snapshot.error}');
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [const Icon(Icons.error_outline, size: 64, color: Colors.red),
               const SizedBox(height: 16),
               Text('خطأ في تحميل $type: ${snapshot.error}'),
               const SizedBox(height: 16),
               ElevatedButton(
                 onPressed: () {
                   setState(() {}); // Force rebuild
                 },
                 child: const Text('إعادة المحاولة'),
               ),
             ],
           ),
         );
       }

       if (snapshot.connectionState == ConnectionState.waiting) {
         return const Center(child: CircularProgressIndicator());
       }

       if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
         return Center(
           child: Column(
             mainAxisAlignment: MainAxisAlignment.center,
             children: [
               Icon(
                 type == 'posts' 
                     ? Icons.post_add_outlined 
                     : Icons.support_agent_outlined,
                 size: 64,
                 color: Colors.grey,
               ),
               const SizedBox(height: 16),
               Text(type == 'posts' ? 'لا توجد منشورات' : 'لا توجد استشارات'),
               const SizedBox(height: 16),
               ElevatedButton(
                 onPressed: () {
                   setState(() {}); // Force rebuild
                 },
                 child: const Text('تحديث'),
               ),
             ],
           ),
         );
       }

       var filteredContent = _filterContent(snapshot.data!.docs, type);

       if (filteredContent.isEmpty) {
         return const Center(
           child: Column(
             mainAxisAlignment: MainAxisAlignment.center,
             children: [
               Icon(Icons.search_off, size: 64, color: Colors.grey),
               SizedBox(height: 16),
               Text('لا يوجد محتوى يطابق معايير البحث'),
             ],
           ),
         );
       }

       return ListView.builder(
         padding: const EdgeInsets.all(16),
         itemCount: filteredContent.length,
         itemBuilder: (context, index) {
           return _buildContentCard(filteredContent[index], type);
         },
       );
     },
   );
 }

 Stream<QuerySnapshot> _buildContentQuery(String collection) {
   Query query = FirebaseFirestore.instance.collection(collection);
   
   // Apply status filter only for consultations
   if (collection == 'consultations' && _contentStatusFilter != 'الكل') {
     query = query.where('status', isEqualTo: _contentStatusFilter);
   }
   
   // Try to order by timestamp, but don't require it
   try {
     return query.snapshots();
   } catch (e) {
     debugPrint('Error fetching $collection: $e');
     return query.snapshots();
   }
 }

 List<QueryDocumentSnapshot> _filterContent(
   List<QueryDocumentSnapshot> content, 
   String collection
 ) {
   if (_contentSearchQuery.isEmpty) return content;
   
   return content.where((doc) {
     final data = doc.data() as Map<String, dynamic>;
     String searchText = '';
     
     if (collection == 'posts') {
       searchText = (data['content'] ?? '').toLowerCase();
       searchText += ' ' + (data['username'] ?? '').toLowerCase();
     } else {
       searchText = (data['title'] ?? '').toLowerCase();
       searchText += ' ' + (data['description'] ?? '').toLowerCase();
     }
     
     return searchText.contains(_contentSearchQuery);
   }).toList();
 }

  Widget _buildContentCard(QueryDocumentSnapshot content, String collection) {
    final contentData = content.data() as Map<String, dynamic>;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    // Get content details based on type
    String title;
    if (collection == 'posts') {
      final contentText = contentData['content'] ?? 'لا يوجد محتوى';
      title = contentText.length > 50 
          ? contentText.substring(0, 50) + '...'
          : contentText;
    } else {
      title = contentData['title'] ?? 'بلا عنوان';
    }
    
    String authorId = collection == 'posts' 
        ? contentData['userId'] ?? 'Unknown'
        : contentData['farmerId'] ?? 'Unknown';
    
    String? status = collection == 'consultations' 
        ? contentData['status'] ?? 'غير معروف'
        : null;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      color: isDarkMode ? Colors.grey[850] : Colors.white,
      child: InkWell(
        onTap: () async {
          if (collection == 'posts') {
            // Navigate to detailed post page
            try {
              final post = Post.fromFirestore(contentData, content.id);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DetailedPostPage(
                    post: post,
                    isLiked: false, // You can implement proper like checking if needed
                    isFollowing: false, // You can implement proper follow checking if needed
                    onPostUpdated: () {
                      // Refresh the stats or any other action needed
                      _loadStats();
                    },
                  ),
                ),
              );
            } catch (e) {
              debugPrint('Error creating post from data: $e');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('خطأ في تحميل تفاصيل المنشور'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          } else {
            // Navigate to consultation chat screen for active/completed consultations
            if (status == 'Active' || status == 'Completed') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ConsultationChatScreen(
                    consultationId: content.id,
                  ),
                ),
              );
            }
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
             Row(
               children: [
                 Icon(
                   collection == 'posts' ? Icons.post_add : Icons.support_agent,
                   color: Theme.of(context).primaryColor,
                 ),
                 const SizedBox(width: 8),
                 Expanded(
                   child: Text(
                     title,
                     style: const TextStyle(
                       fontSize: 16,
                       fontWeight: FontWeight.bold,
                     ),
                     maxLines: 2,
                     overflow: TextOverflow.ellipsis,
                   ),
                 ),
                 if (status != null) _buildContentStatusChip(status),
               ],
             ),
             
             const SizedBox(height: 8),
             
             // Show username directly for posts, or fetch for consultations
             if (collection == 'posts')
               Text(
                 'بواسطة: ${contentData['username'] ?? 'مؤلف مجهول'}',
                 style: TextStyle(
                   color: isDarkMode ? Colors.white70 : Colors.grey[600],
                 ),
               )
             else
               FutureBuilder<Map<String, dynamic>>(
                 future: _getCachedUserData(authorId),
                 builder: (context, userSnapshot) {
                   if (userSnapshot.connectionState == ConnectionState.waiting) {
                     return Text(
                       'جاري تحميل المؤلف...',
                       style: TextStyle(
                         color: isDarkMode ? Colors.white70 : Colors.grey[600],
                       ),
                     );
                   }
                   
                   final authorName = userSnapshot.data?['displayName'] ?? 
                                     userSnapshot.data?['username'] ?? 
                                     'مؤلف مجهول';
                   return Text(
                     'بواسطة: $authorName',
                     style: TextStyle(
                       color: isDarkMode ? Colors.white70 : Colors.grey[600],
                     ),
                   );
                 },
               ),
             
             const SizedBox(height: 8),
             
             Text(
               'تم الإنشاء: ${_formatTimestamp(contentData['timestamp'] ?? contentData['createdAt'])}',
               style: TextStyle(
                 fontSize: 12,
                 color: isDarkMode ? Colors.white60 : Colors.grey[500],
               ),
             ),
             
             // Show additional info for consultations
             if (collection == 'consultations' && contentData['description'] != null) ...[
               const SizedBox(height: 8),
               Text(
                 'الوصف: ${contentData['description']}',
                 style: TextStyle(
                   fontSize: 12,
                   color: isDarkMode ? Colors.white60 : Colors.grey[500],
                 ),
                 maxLines: 2,
                 overflow: TextOverflow.ellipsis,
               ),
             ],
             
             if (contentData['images'] != null && (contentData['images'] as List).isNotEmpty) ...[
               const SizedBox(height: 8),
               Text(
                 'الصور: ${(contentData['images'] as List).length} صورة',
                 style: TextStyle(
                   fontSize: 12,
                   color: isDarkMode ? Colors.white60 : Colors.grey[500],
                 ),
               ),
             ],
             
             const SizedBox(height: 12),
             
             // Action Buttons
             Row(
               mainAxisAlignment: MainAxisAlignment.end,
               children: [
                 // Show approve button only for pending consultations
                 if (status == 'Pending')
                   ElevatedButton.icon(
                     onPressed: () => _approveContent(content.id, collection),
                     icon: const Icon(Icons.check, size: 16),
                     label: const Text('موافقة'),
                     style: ElevatedButton.styleFrom(
                       backgroundColor: Colors.green,
                       foregroundColor: Colors.white,
                       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                     ),
                   ),
                 if (status == 'Pending') const SizedBox(width: 8),
                 ElevatedButton.icon(
                   onPressed: () => _showContentDetails(content, collection),
                   icon: const Icon(Icons.visibility, size: 16),
                   label: const Text('عرض'),
                   style: ElevatedButton.styleFrom(
                     backgroundColor: Colors.blue,
                     foregroundColor: Colors.white,
                     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                   ),
                 ),
                 const SizedBox(width: 8),
                 ElevatedButton.icon(
                   onPressed: () => _deleteContent(content.id, collection, title),
                   icon: const Icon(Icons.delete, size: 16),
                   label: const Text('حذف'),
                   style: ElevatedButton.styleFrom(
                     backgroundColor: Colors.red,
                     foregroundColor: Colors.white,
                     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                   ),
                 ),
               ],
             ),
           ],
         ),
       ),
     ),
   );
 }

 Widget _buildContentStatusChip(String status) {
   Color color;
   IconData icon;
   String arabicStatus;
   
   switch (status.toLowerCase()) {
     case 'active':
       color = Colors.green;
       icon = Icons.check_circle;
       arabicStatus = 'نشط';
       break;
     case 'pending':
       color = Colors.orange;
       icon = Icons.pending;
       arabicStatus = 'قيد الانتظار';
       break;
     case 'completed':
       color = Colors.blue;
       icon = Icons.done_all;
       arabicStatus = 'مكتمل';
       break;
     default:
       color = Colors.grey;
       icon = Icons.help;
       arabicStatus = status;
   }
   
   return Container(
     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
     decoration: BoxDecoration(
       color: color.withOpacity(0.1),
       borderRadius: BorderRadius.circular(16),
     ),
     child: Row(
       mainAxisSize: MainAxisSize.min,
       children: [
         Icon(icon, size: 16, color: color),
         const SizedBox(width: 4),
         Text(
           arabicStatus,
           style: TextStyle(
             color: color,
             fontSize: 12,
             fontWeight: FontWeight.bold,
           ),
         ),
       ],
     ),
   );
 }

 // Utility Methods

 Future<Map<String, dynamic>> _getCachedUserData(String userId) async {
   if (_userCache.containsKey(userId)) {
     return _userCache[userId]!;
   }
   
   try {
     final userDoc = await FirebaseFirestore.instance
         .collection('users')
         .doc(userId)
         .get();
     
     if (userDoc.exists) {
       _userCache[userId] = userDoc.data()!;
       return _userCache[userId]!;
     }
   } catch (e) {
     debugPrint('Error fetching user data: $e');
   }
   
   return {'displayName': 'مستخدم مجهول', 'username': 'مستخدم مجهول'};
 }

 String _formatTimestamp(dynamic timestamp) {
   if (timestamp == null) return 'غير معروف';
   
   DateTime dateTime;
   if (timestamp is Timestamp) {
     dateTime = timestamp.toDate();
   } else if (timestamp is DateTime) {
     dateTime = timestamp;
   } else {
     return 'تاريخ غير صالح';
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

 // Action Methods

 Future<void> _approveUser(String userId) async {
   try {
     await FirebaseFirestore.instance
         .collection('users')
         .doc(userId)
         .update({'isVerified': true});
     
     ScaffoldMessenger.of(context).showSnackBar(
       const SnackBar(
         content: Text('تم الموافقة على المستخدم بنجاح'),
         backgroundColor: Colors.green,
       ),
     );
     
     _loadStats();
   } catch (e) {
     ScaffoldMessenger.of(context).showSnackBar(
       SnackBar(
         content: Text('خطأ في الموافقة على المستخدم: $e'),
         backgroundColor: Colors.red,
       ),
     );
   }
 }

 Future<void> _deleteUser(String userId, String userName) async {
   final confirmed = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('حذف المستخدم'),
       content: Text('هل أنت متأكد من رغبتك في حذف $userName؟ لا يمكن التراجع عن هذا الإجراء.'),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('إلغاء'),
         ),
         TextButton(
           onPressed: () => Navigator.pop(context, true),
           style: TextButton.styleFrom(foregroundColor: Colors.red),
           child: const Text('حذف'),
         ),
       ],
     ),
   );

   if (confirmed == true) {
     try {
       await FirebaseFirestore.instance
           .collection('users')
           .doc(userId)
           .delete();
       
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(
           content: Text('تم حذف المستخدم بنجاح'),
           backgroundColor: Colors.green,
         ),
       );
       
       _loadStats();
     } catch (e) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(
           content: Text('خطأ في حذف المستخدم: $e'),
           backgroundColor: Colors.red,
         ),
       );
     }
   }
 }

 void _showUserDetails(QueryDocumentSnapshot user) {
   final userData = user.data() as Map<String, dynamic>;
   
   showDialog(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('تفاصيل المستخدم'),
       content: SingleChildScrollView(
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           mainAxisSize: MainAxisSize.min,
           children: [
             _buildDetailRow('الاسم', userData['displayName'] ?? userData['username'] ?? 'غير متوفر'),
             _buildDetailRow('البريد الإلكتروني', userData['email'] ?? 'غير متوفر'),
             _buildDetailRow('نوع المستخدم', userData['userType'] ?? 'غير متوفر'),
             _buildDetailRow('الهاتف', userData['phoneNumber'] ?? 'غير متوفر'),
             _buildDetailRow('الحالة', userData['isVerified'] == true ? 'نشط' : 'قيد الانتظار'),
             _buildDetailRow('تاريخ التسجيل', _formatTimestamp(userData['createdAt'] ?? userData['registrationDate'])),
             if (userData['bio'] != null)
               _buildDetailRow('النبذة الشخصية', userData['bio']),
             if (userData['location'] != null)
               _buildDetailRow('الموقع', userData['location']),
           ],
         ),
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context),
           child: const Text('إغلاق'),
         ),
       ],
     ),
   );
 }

 Widget _buildDetailRow(String label, String value) {
   return Padding(
     padding: const EdgeInsets.symmetric(vertical: 4),
     child: Row(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         SizedBox(
           width: 120,
           child: Text(
             '$label:',
             style: const TextStyle(fontWeight: FontWeight.bold),
           ),
         ),
         Expanded(child: Text(value)),
       ],
     ),
   );
 }

 Future<void> _approveContent(String contentId, String collection) async {
   try {
     if (collection == 'consultations') {
       await FirebaseFirestore.instance
           .collection(collection)
           .doc(contentId)
           .update({'status': 'Active'});
       
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(
           content: Text('تم الموافقة على الاستشارة بنجاح'),
           backgroundColor: Colors.green,
         ),
       );
     }
     
     _loadStats();
   } catch (e) {
     ScaffoldMessenger.of(context).showSnackBar(
       SnackBar(
         content: Text('خطأ في الموافقة على المحتوى: $e'),
         backgroundColor: Colors.red,
       ),
     );
   }
 }

 Future<void> _deleteContent(String contentId, String collection, String title) async {
   final confirmed = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('حذف المحتوى'),
       content: Text('هل أنت متأكد من رغبتك في حذف هذا ${collection == 'posts' ? 'المنشور' : 'الاستشارة'}؟ لا يمكن التراجع عن هذا الإجراء.\n\nالعنوان: $title'),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('إلغاء'),
         ),
         TextButton(
           onPressed: () => Navigator.pop(context, true),
           style: TextButton.styleFrom(foregroundColor: Colors.red),
           child: const Text('حذف'),
         ),
       ],
     ),
   );

   if (confirmed == true) {
     try {
       await FirebaseFirestore.instance
           .collection(collection)
           .doc(contentId)
           .delete();
       
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(
           content: Text('تم حذف المحتوى بنجاح'),
           backgroundColor: Colors.green,
         ),
       );
       
       _loadStats();
     } catch (e) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(
           content: Text('خطأ في حذف المحتوى: $e'),
           backgroundColor: Colors.red,
         ),
       );
     }
   }
 }

 void _showContentDetails(QueryDocumentSnapshot content, String collection) {
   final contentData = content.data() as Map<String, dynamic>;
   
   showDialog(
     context: context,
     builder: (context) => AlertDialog(
       title: Text('تفاصيل ${collection == 'posts' ? 'المنشور' : 'الاستشارة'}'),
       content: SingleChildScrollView(
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           mainAxisSize: MainAxisSize.min,
           children: [
             if (collection == 'posts') ...[
               _buildDetailRow('المحتوى', contentData['content'] ?? 'غير متوفر'),
               _buildDetailRow('معرف المؤلف', contentData['userId'] ?? 'غير متوفر'),
               _buildDetailRow('اسم المستخدم', contentData['username'] ?? 'غير متوفر'),
               _buildDetailRow('نوع المستخدم', contentData['userType'] ?? 'غير متوفر'),
               if (contentData['reactions'] != null)
                 _buildDetailRow('التفاعلات', contentData['reactions'].toString()),
             ] else ...[
               _buildDetailRow('العنوان', contentData['title'] ?? 'غير متوفر'),
               _buildDetailRow('الوصف', contentData['description'] ?? 'غير متوفر'),
               _buildDetailRow('معرف المزارع', contentData['farmerId'] ?? 'غير متوفر'),
               _buildDetailRow('الحالة', contentData['status'] ?? 'غير متوفر'),
               _buildDetailRow('الفئة', contentData['category'] ?? 'غير متوفر'),
               _buildDetailRow('الموقع', contentData['location'] ?? 'غير متوفر'),
               if (contentData['price'] != null)
                 _buildDetailRow('السعر', '${contentData['price']} دينار'),
             ],
             _buildDetailRow('تاريخ الإنشاء', _formatTimestamp(contentData['timestamp'] ?? contentData['createdAt'])),
             if (contentData['images'] != null && (contentData['images'] as List).isNotEmpty)
               _buildDetailRow('الصور', '${(contentData['images'] as List).length} صورة'),
           ],
         ),
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context),
           child: const Text('إغلاق'),
         ),
       ],
     ),
   );
 }
}