import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/post_attachment_grid.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import '../models/post.dart';
import '../services/post_service.dart';
import '../services/user_service.dart';
import '../utils/date_formatter.dart';
import 'dart:async';

class PostCard extends StatefulWidget {
  final Post post;
  final bool isLiked;
  final bool isFollowing;
  final VoidCallback onPostUpdated;
  final VoidCallback onLikePressed;
  final VoidCallback onFollowPressed;
  final bool likePending;
  final bool followPending;
  
  const PostCard({
    Key? key, 
    required this.post,
    required this.isLiked,
    required this.isFollowing,
    required this.onPostUpdated,
    required this.onLikePressed,
    required this.onFollowPressed,
    required this.likePending,
    required this.followPending,
  }) : super(key: key);

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with AutomaticKeepAliveClientMixin {
  // Services - using singleton pattern for better performance
  static final PostService _postService = PostService();
  static final UserService _userService = UserService();
  
  // State variables
  bool _isLiked = false;
  bool _isFollowing = false;
  bool _isLikeProcessing = false;
  String? _profileImageUrl;
  String _currentUsername = '';
  late Post _post;
  int _likeCount = 0;
  
  // Comment and rating state variables
  int _commentCount = 0;
  double _rating = 0.0;
  int _ratingCount = 0;
  int? _userRating;
  bool _hasUserCommented = false;
  
  // Attachments cache
  List<PostAttachment>? _imageAttachments;
  List<PostAttachment>? _docAttachments;
  
  // ADDED: Performance optimizations
  Timer? _debounceTimer;
  bool _isDisposed = false;
  static const Duration _debounceDelay = Duration(milliseconds: 300);
  
  // ADDED: Cached network image configuration for better performance
  static final CacheManager _cacheManager = DefaultCacheManager();
  
  @override
  bool get wantKeepAlive => false; // Changed to false for better memory management
  
  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _isFollowing = widget.isFollowing;
    _post = widget.post;
    _likeCount = _post.reactions['like'] ?? 0;
    
    // Initialize comment and rating state
    _commentCount = _post.commentCount ?? 0;
    _rating = _post.rating;
    _ratingCount = _post.ratingCount ?? 0;
    _userRating = _post.userRating;
    _hasUserCommented = _post.hasUserCommented;
    
    _updateAttachmentCache();
    _loadUserData();
    _debouncedFetchStatus();
  }
  
  @override
  void dispose() {
    _isDisposed = true;
    _debounceTimer?.cancel();
    super.dispose();
  }
  
  @override
  void didUpdateWidget(PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (_isDisposed) return;
    
    bool needsUpdate = false;
    
    if (oldWidget.isLiked != widget.isLiked) {
      _isLiked = widget.isLiked;
      needsUpdate = true;
    }
    
    if (oldWidget.isFollowing != widget.isFollowing) {
      _isFollowing = widget.isFollowing;
      needsUpdate = true;
    }
    
    // Enhanced post data update checking with performance optimization
    if (oldWidget.post.id != widget.post.id || 
        oldWidget.post.rating != widget.post.rating || 
        oldWidget.post.ratingCount != widget.post.ratingCount ||
        oldWidget.post.userRating != widget.post.userRating ||
        oldWidget.post.commentCount != widget.post.commentCount ||
        oldWidget.post.hasUserCommented != widget.post.hasUserCommented ||
        !_mapsEqual(oldWidget.post.reactions, widget.post.reactions)) {
      
      _post = widget.post;
      _likeCount = _post.reactions['like'] ?? 0;
      _commentCount = _post.commentCount ?? 0;
      _rating = _post.rating;
      _ratingCount = _post.ratingCount ?? 0;
      _userRating = _post.userRating;
      _hasUserCommented = _post.hasUserCommented;
      _updateAttachmentCache();
      _debouncedFetchStatus();
      needsUpdate = true;
    }
    
    if (needsUpdate && mounted && !_isDisposed) {
      setState(() {});
    }
  }
  
  // ADDED: Debounced status fetching to prevent excessive Firebase calls
  void _debouncedFetchStatus() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () {
      if (!_isDisposed && mounted) {
        _fetchCurrentPostStatus();
      }
    });
  }
  
// OPTIMIZED: Enhanced method to fetch all post data from Firebase with better error handling
Future<void> _fetchCurrentPostStatus() async {
  if (_isDisposed || !mounted) return;
  
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null) return;
  
  try {
    // Use a single batch operation for better performance
    final futures = await Future.wait([
      FirebaseFirestore.instance.collection('posts').doc(_post.id).get(),
      FirebaseFirestore.instance
          .collection('posts')
          .doc(_post.id)
          .collection('comments')
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get(),
      FirebaseFirestore.instance
          .collection('userRatings')
          .doc(userId)
          .collection('ratings')
          .doc(_post.id)
          .get(),
    ]);
    
    if (_isDisposed || !mounted) return;
    
    final postDoc = futures[0] as DocumentSnapshot;
    final commentsQuery = futures[1] as QuerySnapshot;
    final userRatingDoc = futures[2] as DocumentSnapshot;
    
    if (postDoc.exists) {
      final data = postDoc.data() as Map<String, dynamic>;
      
      // Update state in a single setState call for better performance
      setState(() {
        // Like data
        final likes = data['reactions']?['like'] ?? 0;
        final likedUsers = List<String>.from(data['likedUsers'] ?? []);
        _likeCount = likes is int ? likes : 0;
        _isLiked = likedUsers.contains(userId);
        
        // Comment data
        _commentCount = data['commentCount'] ?? 0;
        _hasUserCommented = commentsQuery.docs.isNotEmpty;
        
        // Rating data
        _rating = (data['rating'] ?? 0.0).toDouble();
        _ratingCount = data['ratingCount'] ?? 0;
        
        // FIXED: Proper null checking and type casting for userRating
        if (userRatingDoc.exists) {
          final ratingData = userRatingDoc.data() as Map<String, dynamic>?;
          _userRating = ratingData?['rating'] as int?;
        } else {
          _userRating = null;
        }
      });
    }
  } catch (e) {
    debugPrint('Error fetching post status: $e');
  }
}
  
  // Helper method to compare reaction maps with null safety
  bool _mapsEqual(Map<String, int>? map1, Map<String, int>? map2) {
    if (map1 == null && map2 == null) return true;
    if (map1 == null || map2 == null) return false;
    if (map1.length != map2.length) return false;
    for (String key in map1.keys) {
      if (map1[key] != map2[key]) return false;
    }
    return true;
  }
  
  // OPTIMIZED: Load user data with caching and batch operations
  Future<void> _loadUserData() async {
    if (_isDisposed) return;
    
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      // Load both user data in parallel for better performance
      final futures = await Future.wait([
        _userService.getUserData(widget.post.userId),
        _userService.getUserData(userId),
      ]);
      
      if (_isDisposed || !mounted) return;
      
      final postUserData = futures[0];
      final currentUserData = futures[1];
      
      setState(() {
        if (postUserData != null && postUserData['profileImageUrl'] != null) {
          _profileImageUrl = postUserData['profileImageUrl'];
        }
        
        if (currentUserData != null) {
          _currentUsername = currentUserData['username'] ?? '';
        }
      });
    } catch (e) {
      debugPrint("Error loading user data: $e");
    }
  }
  
  void _updateAttachmentCache() {
    _imageAttachments = _post.attachments.where((a) => a.type == 'image').toList();
    _docAttachments = _post.attachments.where((a) => a.type != 'image').toList();
  }
  
  // OPTIMIZED: Rewritten like toggle method with better performance and debouncing
  Future<void> _toggleLike() async {
    if (_isDisposed || _isLikeProcessing) return;
    
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    setState(() {
      _isLikeProcessing = true;
    });
    
    try {
      final postRef = FirebaseFirestore.instance.collection('posts').doc(_post.id);
      bool shouldSendNotification = false;
      
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        
        if (!postDoc.exists) {
          throw Exception('Post does not exist');
        }
        
        final data = postDoc.data() as Map<String, dynamic>;
        final currentLikes = (data['reactions']?['like'] ?? 0) as int;
        final likedUsers = List<String>.from(data['likedUsers'] ?? []);
        
        bool isCurrentlyLiked = likedUsers.contains(userId);
        
        if (isCurrentlyLiked) {
          // Remove like
          likedUsers.remove(userId);
          transaction.update(postRef, {
            'reactions.like': currentLikes - 1,
            'likedUsers': likedUsers,
          });
          
          // Update local state optimistically
          if (mounted && !_isDisposed) {
            setState(() {
              _isLiked = false;
              _likeCount = currentLikes - 1;
            });
          }
        } else {
          // Add like
          likedUsers.add(userId);
          transaction.update(postRef, {
            'reactions.like': currentLikes + 1,
            'likedUsers': likedUsers,
          });
          
          // Update local state optimistically
          if (mounted && !_isDisposed) {
            setState(() {
              _isLiked = true;
              _likeCount = currentLikes + 1;
            });
          }
          
          // Set flag to send notification (only when adding a like)
          if (_post.userId != userId) {
            shouldSendNotification = true;
          }
        }
      });
      
      // Send notification asynchronously to not block UI
      if (shouldSendNotification && _currentUsername.isNotEmpty) {
        _sendLikeNotification(userId);
      }
      
      // Call the callback to notify parent widgets
      widget.onPostUpdated();
      
    } catch (e) {
      debugPrint('Error toggling like: $e');
      
      // Show error message and refresh state
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء تحديث الإعجاب'))
        );
        
        // Refresh the actual state from Firebase
        _debouncedFetchStatus();
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() {
          _isLikeProcessing = false;
        });
      }
    }
  }
  
  // ADDED: Separate method for sending notifications to improve performance
  void _sendLikeNotification(String userId) {
    // Send notification asynchronously
    FirebaseFirestore.instance.collection('notifications').add({
      'type': 'like',
      'senderId': userId,
      'senderName': _currentUsername,
      'recipientId': _post.userId,
      'postId': _post.id,
      'postContent': _post.content.length > 50 
          ? '${_post.content.substring(0, 50)}...' 
          : _post.content,
      'title': 'إعجاب جديد',
      'body': '$_currentUsername أعجب بمنشورك',
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    }).catchError((error) {
      debugPrint('Error sending like notification: $error');
    });
  }
  
  // OPTIMIZED: Toggle follow with better performance and error handling
  Future<void> _toggleFollow() async {
    if (_isDisposed) return;
    
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    // Store previous state
    final wasFollowing = _isFollowing;
    
    // Optimistic update
    setState(() {
      _isFollowing = !_isFollowing;
    });
    
    try {
      await _userService.toggleFollowUser(_post.userId);
      
      // Send notification asynchronously for new follows
      if (_isFollowing && !wasFollowing && _post.userId != userId && _currentUsername.isNotEmpty) {
        _sendFollowNotification(userId);
      }
      
      widget.onPostUpdated();
    } catch (e) {
      // Revert UI change if operation failed
      if (mounted && !_isDisposed) {
        setState(() {
          _isFollowing = wasFollowing;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء تحديث المتابعة'))
        );
      }
      debugPrint('Error toggling follow: $e');
    }
  }
  
  // ADDED: Separate method for sending follow notifications
  void _sendFollowNotification(String userId) {
    FirebaseFirestore.instance.collection('notifications').add({
      'type': 'follow',
      'senderId': userId,
      'senderName': _currentUsername,
      'recipientId': _post.userId,
      'title': 'متابع جديد',
      'body': '$_currentUsername بدأ بمتابعتك',
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false
    }).catchError((error) {
      debugPrint('Error sending follow notification: $error');
    });
  }
  
  // OPTIMIZED: Navigate to detailed post with better result handling
  void _navigateToDetailedPost() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RepaintBoundary(
          child: DetailedPostPage(
            post: _post,
            isLiked: _isLiked,
            isFollowing: _isFollowing,
            onPostUpdated: widget.onPostUpdated,
          ),
        ),
      ),
    ).then((result) {
      if (_isDisposed || !mounted) return;
      
      // Process the result from DetailedPostPage
      if (result != null && result is Map<String, dynamic> && result['postId'] == _post.id) {
        setState(() {
          // Update like status if it changed
          if (result.containsKey('isLiked')) {
            _isLiked = result['isLiked'];
          }
          
          // Update like count if it changed
          if (result.containsKey('likeCount')) {
            _likeCount = result['likeCount'];
          }
          
          // Update comment status
          if (result.containsKey('commentCount')) {
            _commentCount = result['commentCount'];
          }
          
          // Update rating status
          if (result.containsKey('rating')) {
            _rating = result['rating'];
          }
          
          if (result.containsKey('ratingCount')) {
            _ratingCount = result['ratingCount'];
          }
          
          if (result.containsKey('userRating')) {
            _userRating = result['userRating'];
          }
        });
        
        widget.onPostUpdated();
      } else {
        // Refresh status to ensure consistency
        widget.onPostUpdated();
        _debouncedFetchStatus();
      }
    });
  }
  
  // OPTIMIZED: Navigate to user profile with RepaintBoundary
  void _navigateToUserProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RepaintBoundary(
          child: UserProfilePage(
            userId: _post.userId,
            isCurrentUser: _post.userId == FirebaseAuth.instance.currentUser?.uid, 
            initialPostId: '',
          ),
        ),
      ),
    ).then((_) {
      if (!_isDisposed) {
        widget.onPostUpdated();
      }
    });
  }
  
  // OPTIMIZED: View attachment with better performance
  void _viewAttachment(PostAttachment attachment) {
    if (attachment.type == 'image') {
      _showImageViewer(attachment);
    } else {
      // For non-image files, navigate to detailed post
      _navigateToDetailedPost();
    }
  }
  
  // OPTIMIZED: Image viewer with better performance and memory management
  void _showImageViewer(PostAttachment attachment) {
    showDialog(
      context: context,
      builder: (context) => RepaintBoundary(
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(8),
          child: Stack(
            alignment: Alignment.center,
            children: [
              InteractiveViewer(
                minScale: 0.5,
                maxScale: 3.0,
                child: CachedNetworkImage(
                  imageUrl: attachment.url,
                  cacheManager: _cacheManager,
                  memCacheWidth: 800, // Limit memory usage
                  memCacheHeight: 800,
                  placeholder: (context, url) => const Center(
                    child: RepaintBoundary(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: Colors.black54,
                    child: const Center(
                      child: Icon(
                        Icons.error,
                        color: Colors.white,
                        size: 50,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 20,
                right: 20,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // OPTIMIZED: Options menu with RepaintBoundary and better performance
  void _showOptionsMenu() {
    final isMyPost = _post.userId == FirebaseAuth.instance.currentUser?.uid;
    
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => RepaintBoundary(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('عرض التفاصيل'),
              onTap: () {
                Navigator.pop(context);
                _navigateToDetailedPost();
              },
            ),
            if (isMyPost) ...[
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('تعديل المنشور'),
                onTap: () {
                  Navigator.pop(context);
                  _navigateToDetailedPost();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('حذف المنشور', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeletePost();
                },
              ),
            ],
            if (!isMyPost)
              ListTile(
                leading: Icon(_isFollowing ? Icons.person_remove : Icons.person_add),
                title: Text(_isFollowing ? 'إلغاء متابعة @${_post.username}' : 'متابعة @${_post.username}'),
                onTap: () {
                  Navigator.pop(context);
                  _toggleFollow();
                },
              ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('إغلاق'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
  
  // OPTIMIZED: Delete confirmation with better UX
  void _confirmDeletePost() {
    showDialog(
      context: context,
      builder: (context) => RepaintBoundary(
        child: AlertDialog(
          title: const Text('حذف المنشور'),
          content: const Text('هل أنت متأكد من رغبتك في حذف هذا المنشور؟ لا يمكن التراجع عن هذا الإجراء.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _deletePost();
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
  }
  
  // ADDED: Separate delete method for better organization
  void _deletePost() {
    // Show loading indicator
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: RepaintBoundary(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
            SizedBox(width: 12),
            Text("جاري حذف المنشور..."),
          ],
        ),
        duration: Duration(seconds: 1),
      ),
    );
    
    // Delete post asynchronously
    _postService.deletePost(_post.id).then((success) {
      if (_isDisposed || !mounted) return;
      
      if (success) {
        widget.onPostUpdated();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("حدث خطأ أثناء حذف المنشور"))
        );
      }
    }).catchError((e) {
      if (_isDisposed || !mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("حدث خطأ أثناء حذف المنشور"))
      );
    });
  }
  
  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    if (_isDisposed) {
      return const SizedBox.shrink();
    }
    
    final brightness = Theme.of(context).brightness;
    final isDarkMode = brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    
    final imageAttachments = _imageAttachments ?? [];
    final totalAttachments = _post.attachments.length;
    
    return RepaintBoundary(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        elevation: 4,
        shadowColor: primaryColor.withOpacity(0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        color: cardColor,
        child: InkWell(
          onTap: _navigateToDetailedPost,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Post header with user info
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // User avatar
                    RepaintBoundary(
                      child: UserAvatar(
                        imageUrl: _profileImageUrl,
                        username: _post.username,
                        size: 44,
                        onTap: _navigateToUserProfile,
                        backgroundColor: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // Username and user type
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // Username
                              Text(
                                _post.username,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: primaryColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              // User type
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _post.userType,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: primaryColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          // Post time
                          Text(
                            DateFormatter.getRelativeTimeArabic(_post.createdAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Options menu
                    IconButton(
                      icon: Icon(Icons.more_vert, color: secondaryTextColor),
                      onPressed: _showOptionsMenu,
                    ),
                  ],
                ),
              ),
              
              // Post content preview
              if (_post.content.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    _post.content.length > 100 
                        ? '${_post.content.substring(0, 100)}...' 
                        : _post.content,
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                      fontWeight: _post.isBold ? FontWeight.bold : FontWeight.normal,
                      fontStyle: _post.isItalic ? FontStyle.italic : FontStyle.normal,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              
              // Attachments preview
              if (_post.attachments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Attachments summary
                      if (totalAttachments > 0)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.attach_file,
                                size: 16,
                                color: primaryColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$totalAttachments ملف مرفق',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (imageAttachments.isNotEmpty)
                                Text(
                                  ' (${imageAttachments.length} صورة)',
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      
                      // Attachments grid
                      RepaintBoundary(
                        child: PostAttachmentGrid(
                          attachments: _post.attachments,
                          onAttachmentTap: _viewAttachment,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                ),
                
              // Post image
              if (_post.imageUrl.isNotEmpty && _post.attachments.isEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  width: double.infinity,
                  height: 200,child: RepaintBoundary(
                   child: ClipRRect(
                     borderRadius: const BorderRadius.only(
                       bottomLeft: Radius.circular(8),
                       bottomRight: Radius.circular(8),
                     ),
                     child: CachedNetworkImage(
                       imageUrl: _post.imageUrl,
                       cacheManager: _cacheManager,
                       fit: BoxFit.cover,
                       memCacheWidth: 600, // Limit memory usage
                       memCacheHeight: 400,
                       placeholder: (context, url) => const Center(
                         child: RepaintBoundary(
                           child: CircularProgressIndicator(),
                         ),
                       ),
                       errorWidget: (context, url, error) => Center(
                         child: Icon(
                           Icons.image_not_supported_outlined,
                           color: secondaryTextColor,
                           size: 40,
                         ),
                       ),
                     ),
                   ),
                 ),
               ),
             
             // Post stats
             Padding(
               padding: const EdgeInsets.all(12),
               child: Row(
                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
                 children: [
                   // Likes count - using local _likeCount
                   Row(
                     children: [
                       Icon(
                         Icons.thumb_up,
                         size: 16,
                         color: secondaryTextColor,
                       ),
                       const SizedBox(width: 4),
                       Text(
                         '$_likeCount',
                         style: TextStyle(
                           color: secondaryTextColor,
                           fontSize: 13,
                         ),
                       ),
                     ],
                   ),
                   
                   // Comments count - Using local _commentCount
                   Row(
                     children: [
                       Icon(
                         Icons.comment,
                         size: 16,
                         color: secondaryTextColor,
                       ),
                       const SizedBox(width: 4),
                       Text(
                         '$_commentCount تعليق',
                         style: TextStyle(
                           color: secondaryTextColor,
                           fontSize: 13,
                         ),
                       ),
                     ],
                   ),
                   
                   // Rating - Using local _rating and _ratingCount
                   Row(
                     children: [
                       Icon(
                         Icons.star,
                         size: 16,
                         color: _rating > 0 ? Colors.amber : secondaryTextColor,
                       ),
                       const SizedBox(width: 2),
                       Text(
                         _rating > 0 ? _rating.toStringAsFixed(1) : "0.0",
                         style: TextStyle(
                           color: secondaryTextColor,
                           fontSize: 13,
                         ),
                       ),
                       Text(
                         ' ($_ratingCount)',
                         style: TextStyle(
                           color: secondaryTextColor,
                           fontSize: 12,
                         ),
                       ),
                     ],
                   ),
                 ],
               ),
             ),
             
             // Divider
             Divider(
               height: 1, 
               color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
             ),
             
             // Action buttons
             Row(
               children: [
                 // Like button - improved with processing state
                 Expanded(
                   child: RepaintBoundary(
                     child: InkWell(
                       onTap: _isLikeProcessing ? null : _toggleLike,
                       child: Container(
                         padding: const EdgeInsets.symmetric(vertical: 8),
                         child: Row(
                           mainAxisAlignment: MainAxisAlignment.center,
                           children: [
                             if (_isLikeProcessing)
                               const SizedBox(
                                 width: 20,
                                 height: 20,
                                 child: RepaintBoundary(
                                   child: CircularProgressIndicator(
                                     strokeWidth: 2,
                                   ),
                                 ),
                               )
                             else
                               Icon(
                                 _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined, 
                                 color: _isLiked ? primaryColor : secondaryTextColor, 
                                 size: 20
                               ),
                             const SizedBox(width: 6),
                             Text(
                               'إعجاب',
                               style: TextStyle(
                                 color: _isLiked ? primaryColor : secondaryTextColor,
                                 fontWeight: _isLiked ? FontWeight.bold : FontWeight.normal,
                                 fontSize: 13,
                               ),
                             ),
                           ],
                         ),
                       ),
                     ),
                   ),
                 ),
                 
                 // Comment button - Using local _hasUserCommented
                 Expanded(
                   child: RepaintBoundary(
                     child: InkWell(
                       onTap: _navigateToDetailedPost,
                       child: Container(
                         padding: const EdgeInsets.symmetric(vertical: 8),
                         child: Row(
                           mainAxisAlignment: MainAxisAlignment.center,
                           children: [
                             Icon(
                               _hasUserCommented ? Icons.comment : Icons.comment_outlined, 
                               color: _hasUserCommented ? primaryColor : secondaryTextColor, 
                               size: 20
                             ),
                             const SizedBox(width: 6),
                             Text(
                               'تعليق',
                               style: TextStyle(
                                 color: _hasUserCommented ? primaryColor : secondaryTextColor,
                                 fontWeight: _hasUserCommented ? FontWeight.bold : FontWeight.normal,
                                 fontSize: 13,
                               ),
                             ),
                           ],
                         ),
                       ),
                     ),
                   ),
                 ),
                 
                 // Rate button - Using local _userRating
                 Expanded(
                   child: RepaintBoundary(
                     child: InkWell(
                       onTap: _navigateToDetailedPost,
                       child: Container(
                         padding: const EdgeInsets.symmetric(vertical: 8),
                         child: Row(
                           mainAxisAlignment: MainAxisAlignment.center,
                           children: [
                             Icon(
                               _userRating != null && _userRating! > 0 ? Icons.star : Icons.star_outline, 
                               color: _userRating != null && _userRating! > 0 ? primaryColor : secondaryTextColor, 
                               size: 20
                             ),
                             const SizedBox(width: 6),
                             Text(
                               'تقييم',
                               style: TextStyle(
                                 color: _userRating != null && _userRating! > 0 ? primaryColor : secondaryTextColor,
                                 fontWeight: _userRating != null && _userRating! > 0 ? FontWeight.bold : FontWeight.normal,
                                 fontSize: 13,
                               ),
                             ),
                           ],
                         ),
                       ),
                     ),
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
}