import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/user_service.dart';
import 'package:green_land_firebase/ab_main_page_things/utils/date_formatter.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';

// Enhanced profile image cache for comments with better expiration management
class CommentUserCache {
  static final Map<String, String?> _profileImages = {};
  static final Map<String, DateTime> _lastFetched = {};
  
  // Increased cache duration to 30 minutes - reduces Firestore calls
  static const int _cacheDuration = 30;
  
  static String? getProfileImage(String userId) {
    final lastFetch = _lastFetched[userId];
    if (lastFetch != null && 
        DateTime.now().difference(lastFetch).inMinutes < _cacheDuration &&
        _profileImages.containsKey(userId)) {
      return _profileImages[userId];
    }
    return null;
  }
  
  static void setProfileImage(String userId, String? imageUrl) {
    _profileImages[userId] = imageUrl;
    _lastFetched[userId] = DateTime.now();
  }
  
  // Added cache cleaning method to prevent memory leaks
  static void cleanOldCache() {
    final now = DateTime.now();
    List<String> keysToRemove = [];
    
    for (final entry in _lastFetched.entries) {
      if (now.difference(entry.value).inMinutes > _cacheDuration * 2) {
        keysToRemove.add(entry.key);
      }
    }
    
    for (final key in keysToRemove) {
      _profileImages.remove(key);
      _lastFetched.remove(key);
    }
  }
  
  static void clear() {
    _profileImages.clear();
    _lastFetched.clear();
  }
}

class CommentsSection extends StatefulWidget {
  final Post post;
  final VoidCallback onPostUpdated;
  final Function(Comment) onCommentUpdated;
  
  const CommentsSection({
    Key? key,
    required this.post,
    required this.onPostUpdated,
    required this.onCommentUpdated,
  }) : super(key: key);

  @override
  _CommentsSectionState createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> with AutomaticKeepAliveClientMixin {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  // Track state efficiently with proper memory management
  bool _isSubmittingComment = false;
  bool _isLoadingComments = false;
  late List<Comment> _comments;
  String _currentUsername = '';
  String? _profileImageUrl;
  
  // Maps for O(1) lookups with memory optimization
  final Map<String, bool> _likeStatuses = {};
  final Map<String, bool> _isProcessingLike = {};
  final Map<String, int> _commentIndexMap = {};
  
  @override
  bool get wantKeepAlive => true; // Keep state when navigating
  
  @override
  void initState() {
    super.initState();
    _initializeComments();
    _loadCurrentUserInfo();
    
    // Load comments if not already loaded
    if (widget.post.comments.isEmpty) {
      _loadComments();
    }
    
    // Clean comment cache periodically to avoid memory leaks
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CommentUserCache.cleanOldCache();
    });
  }
  
  @override
  void didUpdateWidget(CommentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Only reinitialize if post ID changed or comments count changed
    if (oldWidget.post.id != widget.post.id || 
        oldWidget.post.comments.length != widget.post.comments.length) {
      _initializeComments();
    }
  }
  
  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
  
  void _initializeComments() {
    // Create a clean copy of the comments list
    _comments = List<Comment>.from(widget.post.comments);
    
    // Clear and reinitialize lookup maps
    _likeStatuses.clear();
    _isProcessingLike.clear();
    _commentIndexMap.clear();
    
    // Build lookup maps for O(1) access
    for (int i = 0; i < _comments.length; i++) {
      final comment = _comments[i];
      _likeStatuses[comment.id] = comment.isLiked;
      _isProcessingLike[comment.id] = false;
      _commentIndexMap[comment.id] = i;
    }
  }
  
  Future<void> _loadComments() async {
    if (_isLoadingComments) return;
    
    setState(() {
      _isLoadingComments = true;
    });
    
    try {
      final comments = await _postService.getComments(widget.post.id);
      if (mounted) {
        setState(() {
          _comments = comments;
          // Update lookup maps
          _likeStatuses.clear();
          _isProcessingLike.clear();
          _commentIndexMap.clear();
          for (int i = 0; i < _comments.length; i++) {
            final comment = _comments[i];
            _likeStatuses[comment.id] = comment.isLiked;
            _isProcessingLike[comment.id] = false;
            _commentIndexMap[comment.id] = i;
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading comments: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingComments = false;
        });
      }
    }
  }
  
  Future<void> _loadCurrentUserInfo() async {
    try {
      // Get current user data efficiently
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      // Get user data in a single query
      final userData = await _userService.getUserData(userId);
      
      if (userData != null && mounted) {
        setState(() {
          _currentUsername = userData['username'] ?? '';
          _profileImageUrl = userData['profileImageUrl'];
        });
      }
    } catch (e) {
      debugPrint('Error loading user info: $e');
    }
  }
  
 Future<void> _submitComment() async {
  final commentContent = _commentController.text.trim();
  if (commentContent.isEmpty || _isSubmittingComment) return;
  
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null) return;
  
  // Set submission flag to prevent multiple submissions
  setState(() {
    _isSubmittingComment = true;
  });
  
  // Clear input and remove keyboard focus immediately to prevent multiple submissions
  final tempContent = commentContent; // Save the content before clearing
  _commentController.clear();
  FocusScope.of(context).unfocus();
  
  try {
    // Add the comment to Firestore
    final newComment = await _postService.addComment(widget.post, tempContent);
    
    if (newComment != null && mounted) {
      setState(() {
        // Add to local list and update lookup maps
        _comments.add(newComment);
        _likeStatuses[newComment.id] = false;
        _isProcessingLike[newComment.id] = false;
        _commentIndexMap[newComment.id] = _comments.length - 1;
      });
      
      // Update parent widget
      widget.onPostUpdated();
      
      // Scroll to new comment
      _scrollToBottom();
    } else {
      _showSnackBar('فشل إضافة التعليق');
    }
  } catch (e) {
    debugPrint('Error adding comment: $e');
    _showSnackBar('حدث خطأ أثناء إضافة التعليق');
  } finally {
    if (mounted) {
      setState(() {
        _isSubmittingComment = false;
      });
    }
  }
}
  
  void _scrollToBottom() {
    // Wait for layout to complete
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }
  
  Future<void> _toggleCommentLike(Comment comment) async {
    // Prevent double-taps
    if (_isProcessingLike[comment.id] == true) return;
    
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    // Get comment index from lookup map - O(1) operation
    final commentIndex = _commentIndexMap[comment.id];
    if (commentIndex == null) return;
    
    // Store current like state
    final wasLiked = _likeStatuses[comment.id] ?? comment.isLiked;
    
    // Update UI immediately for responsiveness
    setState(() {
      _isProcessingLike[comment.id] = true;
      _likeStatuses[comment.id] = !wasLiked;
      
      // Update like count
      if (!wasLiked) {
        _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
      } else {
        _comments[commentIndex].likeCount = math.max(0, (_comments[commentIndex].likeCount ?? 1) - 1);
      }
    });
    
    try {
      // Update in Firestore
      final result = await _postService.toggleCommentLike(widget.post, comment);
      
      // If server result differs from local state, correct it
      if (result != (!wasLiked) && mounted) {
        setState(() {
          _likeStatuses[comment.id] = result;
          
          // Fix count if needed
          if (result) {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
          } else {
            _comments[commentIndex].likeCount = math.max(0, (_comments[commentIndex].likeCount ?? 1) - 1);
          }
        });
      }
      
      // Update comment
      _comments[commentIndex].isLiked = _likeStatuses[comment.id] ?? false;
      
      // Notify parent
      widget.onCommentUpdated(_comments[commentIndex]);
      
    } catch (e) {
      debugPrint('Error toggling comment like: $e');
      _showSnackBar('حدث خطأ في تسجيل الإعجاب');
      
      // Revert on error
      if (mounted) {
        setState(() {
          _likeStatuses[comment.id] = wasLiked;
          if (wasLiked) {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
          } else {
            _comments[commentIndex].likeCount = math.max(0, (_comments[commentIndex].likeCount ?? 1) - 1);
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingLike[comment.id] = false;
        });
      }
    }
  }
  
  void _showEditCommentDialog(Comment comment) {
    final TextEditingController editController = TextEditingController(text: comment.content);
    final primaryColor = Theme.of(context).primaryColor;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'تعديل التعليق',
          style: TextStyle(
            color: primaryColor,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: TextField(
          controller: editController,
          decoration: const InputDecoration(
            hintText: 'محتوى التعليق',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          textDirection: TextDirection.rtl,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'إلغاء',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (editController.text.isNotEmpty) {
                Navigator.pop(context);
                await _updateComment(comment, editController.text);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
            ),
            child: const Text(
              'حفظ',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _updateComment(Comment comment, String newContent) async {
    try {
      final success = await _postService.updateComment(
        widget.post, 
        comment.id, 
        newContent
      );
      
      if (success) {
        // Efficiently update comment using index map - O(1) operation
        final commentIndex = _commentIndexMap[comment.id];
        if (commentIndex != null && mounted) {
          setState(() {
            _comments[commentIndex].content = newContent;
          });
          
          // Notify parent
          widget.onPostUpdated();
          widget.onCommentUpdated(_comments[commentIndex]);
        }
      } else {
        _showSnackBar('فشل تحديث التعليق');
      }
    } catch (e) {
      debugPrint('Error updating comment: $e');
      _showSnackBar('حدث خطأ أثناء تحديث التعليق');
    }
  }
  
  void _showDeleteCommentConfirmation(Comment comment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'حذف التعليق',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: const Text(
          'هل أنت متأكد من رغبتك في حذف هذا التعليق؟',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'إلغاء',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteComment(comment);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text(
              'حذف',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _deleteComment(Comment comment) async {
    try {
      final success = await _postService.deleteComment(widget.post, comment.id);
      
      if (success && mounted) {
        // First get the index - O(1) operation
        final commentIndex = _commentIndexMap[comment.id];
        
        // Update state
        setState(() {
          if (commentIndex != null) {
            _comments.removeAt(commentIndex);
          } else {
            _comments.removeWhere((c) => c.id == comment.id);
          }
          
          // Clean up lookup maps
          _likeStatuses.remove(comment.id);
          _isProcessingLike.remove(comment.id);
          _commentIndexMap.remove(comment.id);
          
          // Rebuild index map as indices have changed
          for (int i = 0; i < _comments.length; i++) {
            _commentIndexMap[_comments[i].id] = i;
          }
        });
        
        // Notify parent
        widget.onPostUpdated();
      } else {
        _showSnackBar('فشل حذف التعليق');
      }
    } catch (e) {
      debugPrint('Error deleting comment: $e');
      _showSnackBar('حدث خطأ أثناء حذف التعليق');
    }
  }
  
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message))
    );
  }
  
  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    
    return Column(
      children: [
        // Comments section title - using const for static parts
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(Icons.comment, color: primaryColor),
              const SizedBox(width: 8),
              Text(
                'التعليقات',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_comments.length}',
                  style: TextStyle(
                    fontSize: 14,
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        
        // Comments list with optimized rendering
        Expanded(
          child: _isLoadingComments
              ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(primaryColor)))
              : _comments.isEmpty
                  ? _buildEmptyCommentsView(secondaryTextColor!)
                  : ListView.builder(
                      controller: _scrollController,
                      itemCount: _comments.length,
                      padding: const EdgeInsets.only(bottom: 16),
                      // Use a key to help Flutter track items
                      key: PageStorageKey('comments_${widget.post.id}'),
                      // Added ListView optimization
                      addAutomaticKeepAlives: false,
                      // Apply cacheExtent for better scroll performance
                      cacheExtent: 600,
                      itemBuilder: (context, index) {
                        final comment = _comments[index];
                        return _buildCommentItem(
                          comment, 
                          primaryColor, 
                          cardColor!, 
                          textColor, 
                          secondaryTextColor!, 
                          isDarkMode
                        );
                      },
                    ),
        ),
        
        // Comment input optimized to avoid rebuilds
        _buildCommentInput(primaryColor, cardColor!, textColor, isDarkMode),
      ],
    );
  }
  
  // Extract empty state to a separate method
  Widget _buildEmptyCommentsView(Color secondaryTextColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.comment_outlined,
              size: 48,
              color: secondaryTextColor,
            ),
            const SizedBox(height: 8),
            Text(
              'لا توجد تعليقات حتى الآن',
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'كن أول من يعلق!',
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildCommentItem(Comment comment, Color primaryColor, Color cardColor, Color textColor, Color secondaryTextColor, bool isDarkMode) {
    final isCurrentUserComment = FirebaseAuth.instance.currentUser?.uid == comment.userId;
    final likeCount = comment.likeCount ?? 0;
    final isLiked = _likeStatuses[comment.id] ?? comment.isLiked;
    final isProcessing = _isProcessingLike[comment.id] ?? false;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Optimized user avatar with caching
            _buildUserAvatar(comment.userId, comment.username, primaryColor),
            const SizedBox(width: 8),
            
            // Comment content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        comment.username,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        DateFormatter.getRelativeTimeArabic(comment.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: secondaryTextColor,
                        ),
                      ),
                      const Spacer(),
                      if (isCurrentUserComment)
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, color: secondaryTextColor, size: 16),
                          onSelected: (value) {
                            if (value == 'edit') {
                              _showEditCommentDialog(comment);
                            } else if (value == 'delete') {
                              _showDeleteCommentConfirmation(comment);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit, color: Colors.blue, size: 16),
                                  SizedBox(width: 8),
                                  Text('تعديل', style: TextStyle(fontSize: 13)),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete, color: Colors.red, size: 16),
                                  SizedBox(width: 8),
                                  Text('حذف', style: TextStyle(fontSize: 13)),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.content,
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      // Like button with loading indicator
                      isProcessing
                          ? Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                                ),
                              ),
                            )
                          : InkWell(
                              onTap: () => _toggleCommentLike(comment),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                                      size: 16,
                                      color: isLiked ? primaryColor : secondaryTextColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'إعجاب',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isLiked ? primaryColor : secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      
                      // Like count with conditional rendering
                      if (likeCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$likeCount',
                            style: TextStyle(
                              fontSize: 11,
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  // Optimized user avatar with cached profile image and RepaintBoundary
  Widget _buildUserAvatar(String userId, String username, Color primaryColor) {
    // Check if profile image is cached
    final cachedImage = CommentUserCache.getProfileImage(userId);
    
    if (cachedImage != null) {
      // Use cached image directly with RepaintBoundary for rendering optimization
      return RepaintBoundary(
        child: UserAvatar(
          imageUrl: cachedImage,
          username: username,
          size: 32,
          backgroundColor: primaryColor,
        ),
      );
    }
    
    // Not in cache, use FutureBuilder to fetch once
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get(),
      builder: (context, snapshot) {
        String? profileImageUrl;
        
        if (snapshot.hasData && snapshot.data != null) {
          final userData = snapshot.data!.data() as Map<String, dynamic>?;
          if (userData != null) {
            profileImageUrl = userData['profileImageUrl'];
            
            // Cache for future use
            CommentUserCache.setProfileImage(userId, profileImageUrl);
          }
        }
        
        return RepaintBoundary(
          child: UserAvatar(
            imageUrl: profileImageUrl,
            username: username,
            size: 32,
            backgroundColor: primaryColor,
          ),
        );
      },
    );
  }
  
  Widget _buildCommentInput(Color primaryColor, Color cardColor, Color textColor, bool isDarkMode) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              // User avatar with efficient rendering using RepaintBoundary
              RepaintBoundary(
                child: UserAvatar(
                  imageUrl: _profileImageUrl,
                  username: _currentUsername,
                  size: 32,
                  backgroundColor: primaryColor,
                ),
              ),
              const SizedBox(width: 8),
              
              // Comment input field
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: TextField(
                    controller: _commentController,
                    decoration: InputDecoration(
                      hintText: 'أضف تعليقًا...',
                      hintStyle: TextStyle(color: textColor.withOpacity(0.5)),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    style: TextStyle(color: textColor),
                    maxLines: null,
                    textDirection: TextDirection.rtl,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              
              // Send button with loading state
              _isSubmittingComment
                  ? Padding(
                      padding: const EdgeInsets.all(8),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                        ),
                      ),
                    )
                  : IconButton(
                      icon: Icon(Icons.send, color: primaryColor),
                      onPressed: _submitComment,
                      splashRadius: 20,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}