import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/detailed_post_page.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/post_attachment_grid.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import '../models/post.dart';
import '../models/comment.dart';
import '../services/post_service.dart';
import '../services/user_service.dart';
import '../utils/date_formatter.dart';

class PostCard extends StatefulWidget {
  final Post post;
  final bool isLiked;
  final bool isFollowing;
  final VoidCallback onPostUpdated;

  const PostCard({
    Key? key, 
    required this.post,
    required this.isLiked,
    required this.isFollowing,
    required this.onPostUpdated,
  }) : super(key: key);

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLiked = false;
  bool _isFollowing = false;
  String? _profileImageUrl;
  String _currentUsername = '';
  late Post _post; // Add local post to track rating changes
  
  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _isFollowing = widget.isFollowing;
    // Create a local copy of the post to track changes
    _post = widget.post;
    _loadUserProfileImage();
    _loadCurrentUsername();
    _fetchLatestRatingData(); // Add this to fetch latest rating
  }
  
  @override
  void didUpdateWidget(PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLiked != widget.isLiked) {
      setState(() {
        _isLiked = widget.isLiked;
      });
    }
    if (oldWidget.isFollowing != widget.isFollowing) {
      setState(() {
        _isFollowing = widget.isFollowing;
      });
    }
    if (oldWidget.post.id != widget.post.id || 
        oldWidget.post.rating != widget.post.rating || 
        oldWidget.post.ratingCount != widget.post.ratingCount) {
      setState(() {
        _post = widget.post;
      });
      _fetchLatestRatingData(); // Refresh rating data when post changes
    }
  }
  
  // Add this method to fetch the latest rating data
  Future<void> _fetchLatestRatingData() async {
    try {
      final postDoc = await _firestore.collection('posts').doc(_post.id).get();
      final data = postDoc.data();
      
      if (data != null && mounted) {
        setState(() {
          _post = Post(
            id: _post.id,
            username: _post.username,
            content: _post.content,
            reactions: _post.reactions,
            userType: _post.userType,
            userId: _post.userId,
            imageUrl: _post.imageUrl,
            isBold: _post.isBold,
            isItalic: _post.isItalic,
            userProfileImage: _post.userProfileImage,
            createdAt: _post.createdAt,
            commentCount: _post.commentCount,
            rating: (data['rating'] ?? 0.0).toDouble(),
            ratingCount: data['ratingCount'] ?? 0,
            userRating: _post.userRating,
            hasUserCommented: _post.hasUserCommented,
            comments: _post.comments,
            attachments: _post.attachments,
          );
        });
      }
      
      // Also fetch the user's own rating if any
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId != null) {
        final userRatingDoc = await _firestore
            .collection('userRatings')
            .doc(userId)
            .collection('ratings')
            .doc(_post.id)
            .get();
            
        if (userRatingDoc.exists && mounted) {
          setState(() {
            _post = Post(
              id: _post.id,
              username: _post.username,
              content: _post.content,
              reactions: _post.reactions,
              userType: _post.userType,
              userId: _post.userId,
              imageUrl: _post.imageUrl,
              isBold: _post.isBold,
              isItalic: _post.isItalic,
              userProfileImage: _post.userProfileImage,
              createdAt: _post.createdAt,
              commentCount: _post.commentCount,
              rating: _post.rating,
              ratingCount: _post.ratingCount,
              userRating: userRatingDoc.data()?['rating'],
              hasUserCommented: _post.hasUserCommented,
              comments: _post.comments,
              attachments: _post.attachments,
            );
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching latest rating data: $e');
    }
  }
  
  Future<void> _loadUserProfileImage() async {
    try {
      final userData = await _userService.getUserData(widget.post.userId);
      if (userData != null && userData['profileImageUrl'] != null) {
        if (mounted) {
          setState(() {
            _profileImageUrl = userData['profileImageUrl'];
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading profile image: $e");
    }
  }
  
  Future<void> _loadCurrentUsername() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      final userData = await _userService.getUserData(userId);
      if (userData != null && mounted) {
        setState(() {
          _currentUsername = userData['username'] ?? '';
        });
      }
    } catch (e) {
      debugPrint('Error loading username: $e');
    }
  }
  
Future<void> _toggleLike() async {
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null) return;
  
  // Store previous state to revert if needed
  final previousIsLiked = _isLiked;
  
  // Update UI immediately for better user experience
  setState(() {
    _isLiked = !_isLiked;
  });
  
  try {
    // IMPORTANT: Use the updated post service method that returns the actual Firestore result
    final result = await _postService.toggleLikePost(_post);
    
    // Send notification if user likes another user's post
    if (result && _post.userId != userId) {
      await _firestore.collection('notifications').add({
        'type': 'like',
        'senderId': userId,
        'senderName': _currentUsername,
        'recipientId': _post.userId,
        'postId': _post.id,
        'postTitle': _post.content.length > 50 ? _post.content.substring(0, 50) + '...' : _post.content,
        'title': 'إعجاب جديد بمنشورك',
        'body': '$_currentUsername أعجب بمنشورك',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false
      });
    }
    
    // If result doesn't match our UI state, revert back
    if (result != _isLiked && mounted) {
      setState(() {
        _isLiked = result; // Use the actual result from Firestore
      });
    }
    
    // Always refresh data for the parent widget
    widget.onPostUpdated();
  } catch (e) {
    // Revert UI change if operation failed
    if (mounted) {
      setState(() {
        _isLiked = previousIsLiked;
      });
    }
    debugPrint('Error toggling like: $e');
  }
}
  
  Future<void> _toggleFollow() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    // Update UI immediately for better user experience
    setState(() {
      _isFollowing = !_isFollowing;
    });
    
    try {
      final result = await _userService.toggleFollowUser(_post.userId);
      
      // Send notification if user follows another user
      if (result && _post.userId != userId) {
        await _firestore.collection('notifications').add({
          'type': 'follow',
          'senderId': userId,
          'senderName': _currentUsername,
          'recipientId': _post.userId,
          'title': 'متابع جديد',
          'body': '$_currentUsername بدأ بمتابعتك',
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false
        });
      }
      
      // If result doesn't match our UI state, revert back
      if (result != _isFollowing && mounted) {
        setState(() {
          _isFollowing = result;
        });
      }
      
      widget.onPostUpdated();
    } catch (e) {
      // Revert UI change if operation failed
      if (mounted) {
        setState(() {
          _isFollowing = !_isFollowing;
        });
      }
      debugPrint('Error toggling follow: $e');
    }
  }
  
  void _navigateToDetailedPost() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetailedPostPage(
          post: _post, // Pass local post to ensure rating is current
          isLiked: _isLiked,
          isFollowing: _isFollowing,
          onPostUpdated: () {
            _fetchLatestRatingData(); // Refresh ratings when returning from post
            widget.onPostUpdated();
          },
        ),
      ),
    ).then((_) {
      // Refresh data when returning from detail page
      _fetchLatestRatingData();
      widget.onPostUpdated();
    });
  }
  
  void _navigateToUserProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UserProfilePage(
          userId: _post.userId,
          isCurrentUser: _post.userId == FirebaseAuth.instance.currentUser?.uid, initialPostId: '',
        ),
      ),
    ).then((_) {
      // Refresh data when returning from profile page
      widget.onPostUpdated();
    });
  }
  
  void _viewAttachment(PostAttachment attachment) {
    // Show the attachment in a viewer based on type
    if (attachment.type == 'image') {
      _showImageViewer(attachment);
    } else {
      _navigateToDetailedPost(); // For now, just go to detailed post for other types
    }
  }
  
  void _showImageViewer(PostAttachment attachment) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.all(8),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 3.0,
              child: CachedNetworkImage(
                imageUrl: attachment.url,
                placeholder: (context, url) => Container(
                  color: Colors.black54,
                  child: Center(
                    child: PlantLoadingIndicator(),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: Colors.black54,
                  child: Center(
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
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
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
    );
  }
  
  void _showOptionsMenu() {
    final isMyPost = _post.userId == FirebaseAuth.instance.currentUser?.uid;
    
    showModalBottomSheet(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            leading: Icon(Icons.visibility),
            title: Text('عرض التفاصيل'),
            onTap: () {
              Navigator.pop(context);
              _navigateToDetailedPost();
            },
          ),
          if (isMyPost) ...[
            ListTile(
              leading: Icon(Icons.edit),
              title: Text('تعديل المنشور'),
              onTap: () {
                Navigator.pop(context);
                _editPost();
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('حذف المنشور', style: TextStyle(color: Colors.red)),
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
            leading: Icon(Icons.close),
            title: Text('إغلاق'),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
  
  void _editPost() {
    // Implementation will be added in the detailed post page
    _navigateToDetailedPost();
  }
  
  void _confirmDeletePost() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف المنشور'),
        content: Text('هل أنت متأكد من رغبتك في حذف هذا المنشور؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final success = await _postService.deletePost(_post.id);
                if (success) {
                  widget.onPostUpdated();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("حدث خطأ أثناء حذف المنشور"))
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("حدث خطأ أثناء حذف المنشور"))
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('حذف'),
          ),
        ],
      ),
    );
  }
  
  // Updated method to build post stats with rating and comments swapped
  Widget _buildPostStats(Color secondaryTextColor) {
    return Padding(
      padding: EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Likes count
          Row(
            children: [
              Icon(
                Icons.thumb_up,
                size: 16,
                color: secondaryTextColor,
              ),
              SizedBox(width: 4),
              Text(
                '${_post.reactions["like"] ?? 0}',
                style: TextStyle(
                  color: secondaryTextColor,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          
          // Comments count (now in the middle)
          Row(
            children: [
              Icon(
                Icons.comment,
                size: 16,
                color: secondaryTextColor,
              ),
              SizedBox(width: 4),
              Text(
                '${_post.commentCount ?? 0} تعليق',
                style: TextStyle(
                  color: secondaryTextColor,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          
          // Rating (now on the right)
          Row(
            children: [
              Icon(
                Icons.star,
                size: 16,
                color: _post.rating > 0 ? Colors.amber : secondaryTextColor,
              ),
              SizedBox(width: 2),
              Text(
                _post.rating > 0 ? _post.rating.toStringAsFixed(1) : "0.0",
                style: TextStyle(
                  color: secondaryTextColor,
                  fontSize: 13,
                ),
              ),
              Text(
                ' (${_post.ratingCount ?? 0})',
                style: TextStyle(
                  color: secondaryTextColor,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    
    // Get total attachments count for display
    final imageAttachments = _post.attachments.where((a) => a.type == 'image').toList();
    final docAttachments = _post.attachments.where((a) => a.type != 'image').toList();
    final totalAttachments = _post.attachments.length;
    
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
              padding: EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // User avatar
                  UserAvatar(
                    imageUrl: _profileImageUrl,
                    username: _post.username,
                    size: 44,
                    onTap: _navigateToUserProfile,
                    backgroundColor: primaryColor,
                  ),
                  SizedBox(width: 12),
                  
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
                            SizedBox(width: 8),
                            // User type
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                        SizedBox(height: 2),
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
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Attachments summary
                    if (totalAttachments > 0)
                      Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.attach_file,
                              size: 16,
                              color: primaryColor,
                            ),
                            SizedBox(width: 4),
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
                    PostAttachmentGrid(
                      attachments: _post.attachments,
                      onAttachmentTap: _viewAttachment,
                      compact: true, // Show in compact mode in the card
                    ),
                  ],
                ),
              ),
              
            // Post image (if available and no attachments)
            if (_post.imageUrl.isNotEmpty && _post.attachments.isEmpty)
              Container(
                margin: EdgeInsets.only(top: 8),
                width: double.infinity,
                height: 200,
                child: ClipRRect(
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: _post.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Center(
                    child: PlantLoadingIndicator(),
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
            
            // Post stats (like count, comment count, rating) - USING THE NEW METHOD
            _buildPostStats(secondaryTextColor!),
            
            // Divider
            Divider(height: 1, color: isDarkMode ? Colors.grey[700] : Colors.grey[300]),
            
            // Action buttons
// Action buttons section - updated to make all buttons use the same color
Row(
  children: [
    // Like button
    Expanded(
      child: _buildActionButton(
        icon: Icons.thumb_up_outlined,
        filledIcon: Icons.thumb_up,
        color: secondaryTextColor ?? Colors.grey,
        label: 'إعجاب',
        onTap: _toggleLike,
        isFilled: _isLiked,
      ),
    ),
    
    // Comment button
    Expanded(
      child: _buildActionButton(
        icon: Icons.comment_outlined,
        filledIcon: Icons.comment,
        color: secondaryTextColor ?? Colors.grey,
        label: 'تعليق',
        onTap: _navigateToDetailedPost,
        isFilled: _post.hasUserCommented,
      ),
    ),
    
    // Rate button - now uses the same color when filled (primaryColor instead of amber)
    Expanded(
      child: _buildActionButton(
        icon: Icons.star_outline,
        filledIcon: Icons.star,
        color: secondaryTextColor ?? Colors.grey,
        label: 'تقييم',
        onTap: _navigateToDetailedPost,
        isFilled: _post.userRating != null && _post.userRating! > 0,
        // Remove this line to use the default primaryColor:
        // activeColor: Colors.amber,
      ),
    ),
  ],
),
          ],
        ),
      ),
    );
  }
  
  Widget _buildActionButton({
    required IconData icon,
    required IconData filledIcon,
    required Color color,
    required String label,
    required VoidCallback onTap,
    required bool isFilled,
    Color? activeColor,
  }) {
    final Color effectiveActiveColor = activeColor ?? Theme.of(context).primaryColor;
    
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isFilled ? filledIcon : icon, 
              color: isFilled ? effectiveActiveColor : color, 
              size: 20
            ),
            SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isFilled ? effectiveActiveColor : color,
                fontWeight: isFilled ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}