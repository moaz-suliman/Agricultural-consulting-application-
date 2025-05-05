import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/user_service.dart';
import 'package:green_land_firebase/ab_main_page_things/utils/date_formatter.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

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

class _CommentsSectionState extends State<CommentsSection> {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  bool _isSubmittingComment = false;
  List<Comment> _comments = [];
  String _currentUsername = '';
  String? _profileImageUrl;
  Map<String, bool> _likeStatuses = {}; // Track like status for each comment
  Map<String, bool> _isProcessingLike = {}; // Track which comments are being processed
  
  @override
  void initState() {
    super.initState();
    _loadCurrentUserInfo();
    _initializeComments();
  }
  
  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
  
  void _initializeComments() {
    // Create a local copy of comments to avoid duplicate display
    _comments = List<Comment>.from(widget.post.comments);
    
    // Initialize like statuses
    for (var comment in _comments) {
      _likeStatuses[comment.id] = comment.isLiked;
    }
  }
  
  Future<void> _loadCurrentUserInfo() async {
    try {
      final username = await _userService.getCurrentUsername();
      final userData = await _userService.getCurrentUserData();
      
      if (mounted) {
        setState(() {
          _currentUsername = username;
          _profileImageUrl = userData?['profileImageUrl'];
        });
      }
    } catch (e) {
      debugPrint('Error loading user info: $e');
    }
  }
  
  Future<void> _submitComment() async {
    if (_commentController.text.trim().isEmpty || _isSubmittingComment) return;
    
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    setState(() {
      _isSubmittingComment = true;
    });
    
    final commentContent = _commentController.text.trim();
    
    try {
      final newComment = await _postService.addComment(widget.post, commentContent);
      
      if (newComment != null) {
        // Add comment to local list
        setState(() {
          _comments.add(newComment);
          // Initialize like status for new comment
          _likeStatuses[newComment.id] = false;
        });
        
        // Send notification if commenting on another user's post
        if (widget.post.userId != userId) {
          await _firestore.collection('notifications').add({
            'type': 'comment',
            'senderId': userId,
            'senderName': _currentUsername,
            'recipientId': widget.post.userId,
            'postId': widget.post.id,
            'postTitle': widget.post.content.length > 50 ? widget.post.content.substring(0, 50) + '...' : widget.post.content,
            'commentId': newComment.id,
            'commentContent': commentContent.length > 50 ? commentContent.substring(0, 50) + '...' : commentContent,
            'title': 'تعليق جديد على منشورك',
            'body': '$_currentUsername علق على منشورك',
            'createdAt': FieldValue.serverTimestamp(),
            'isRead': false
          });
        }
        
        // Clear the input field
        _commentController.clear();
        FocusScope.of(context).unfocus();
        
        // Update the parent widget
        widget.onPostUpdated();
        
        // Scroll to bottom to show new comment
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }
  
Future<void> _toggleCommentLike(Comment comment) async {
  // Prevent multiple clicks
  if (_isProcessingLike[comment.id] == true) return;
  
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null) return;
  
  setState(() {
    _isProcessingLike[comment.id] = true;
  });
  
  try {
    final commentIndex = _comments.indexWhere((c) => c.id == comment.id);
    if (commentIndex == -1) return;
    
    // Store the current state before updating
    final wasLiked = _comments[commentIndex].isLiked;
    
    // Update UI immediately
    setState(() {
      _comments[commentIndex].isLiked = !wasLiked;
      _likeStatuses[comment.id] = !wasLiked;
      
      // Update like count
      if (!wasLiked) {
        _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
      } else {
        _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) - 1;
      }
    });
    
    // Update in the backend
    final result = await _postService.toggleCommentLike(widget.post, comment);
    
    // Send notification if liking a comment from another user
    if (!wasLiked && comment.userId != userId) {
      await _firestore.collection('notifications').add({
        'type': 'comment_like',
        'senderId': userId,
        'senderName': _currentUsername,
        'recipientId': comment.userId,
        'postId': widget.post.id,
        'postTitle': widget.post.content.length > 50 ? widget.post.content.substring(0, 50) + '...' : widget.post.content,
        'commentId': comment.id,
        'commentContent': comment.content.length > 50 ? comment.content.substring(0, 50) + '...' : comment.content,
        'title': 'إعجاب بتعليقك',
        'body': '$_currentUsername أعجب بتعليقك',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false
      });
    }
    
    // If the backend response differs from our UI state, correct it
    if (result != (!wasLiked) && mounted) {
      setState(() {
        _comments[commentIndex].isLiked = result;
        _likeStatuses[comment.id] = result;
        
        // Fix the count if needed
        if (result != (!wasLiked)) {
          if (result) {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
          } else {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) - 1;
          }
        }
      });
    }
    
    // Notify the parent
    widget.onCommentUpdated(_comments[commentIndex]);
    
  } catch (e) {
    debugPrint('Error toggling comment like: $e');
    _showSnackBar('حدث خطأ في تسجيل الإعجاب');
    
    // Revert state on error
    if (mounted) {
      final commentIndex = _comments.indexWhere((c) => c.id == comment.id);
      if (commentIndex != -1) {
        setState(() {
          _comments[commentIndex].isLiked = !_comments[commentIndex].isLiked;
          _likeStatuses[comment.id] = _comments[commentIndex].isLiked;
          
          // Revert the count
          if (_comments[commentIndex].isLiked) {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) - 1;
          } else {
            _comments[commentIndex].likeCount = (_comments[commentIndex].likeCount ?? 0) + 1;
          }
        });
      }
    }
  } finally {
    setState(() {
      _isProcessingLike[comment.id] = false;
    });
  }
}
  
  void _showEditCommentDialog(Comment comment) {
    final TextEditingController editController = TextEditingController(text: comment.content);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'تعديل التعليق',
          style: TextStyle(
            color: Theme.of(context).primaryColor,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: TextField(
          controller: editController,
          decoration: InputDecoration(
            hintText: 'محتوى التعليق',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          textDirection: TextDirection.rtl,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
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
              backgroundColor: Theme.of(context).primaryColor,
            ),
            child: Text(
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
        // Update local comment
        final commentIndex = _comments.indexOf(comment);
        if (commentIndex != -1) {
          setState(() {
            _comments[commentIndex].content = newContent;
          });
        }
        
        widget.onPostUpdated();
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
        title: Text(
          'حذف التعليق',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في حذف هذا التعليق؟',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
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
            child: Text(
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
      
      if (success) {
        // Remove comment from local list
        setState(() {
          _comments.removeWhere((c) => c.id == comment.id);
          _likeStatuses.remove(comment.id);
          _isProcessingLike.remove(comment.id);
        });
        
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
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    
    return Column(
      children: [
        // Comments section title
        Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(Icons.comment, color: primaryColor),
              SizedBox(width: 8),
              Text(
                'التعليقات',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
        
        // Comments list
        Expanded(
          child: _comments.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.comment_outlined,
                          size: 48,
                          color: secondaryTextColor,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'لا توجد تعليقات حتى الآن',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 4),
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
                )
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: _comments.length,
                  padding: EdgeInsets.only(bottom: 16),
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
        
        // Comment input
        _buildCommentInput(primaryColor, cardColor!, textColor, isDarkMode),
      ],
    );
  }
  
  Widget _buildCommentItem(Comment comment, Color primaryColor, Color cardColor, Color textColor, Color secondaryTextColor, bool isDarkMode) {
    final isCurrentUserComment = FirebaseAuth.instance.currentUser?.uid == comment.userId;
    final likeCount = comment.likeCount ?? 0;
    final isLiked = _likeStatuses[comment.id] ?? comment.isLiked;
    final isProcessing = _isProcessingLike[comment.id] ?? false;
    
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User avatar
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(comment.userId)
                  .snapshots(),
              builder: (context, snapshot) {
                String? profileImageUrl;
                if (snapshot.hasData && snapshot.data != null) {
                  final userData = snapshot.data!.data() as Map<String, dynamic>?;
                  if (userData != null) {
                    profileImageUrl = userData['profileImageUrl'];
                  }
                }
                
                return UserAvatar(
                  imageUrl: profileImageUrl,
                  username: comment.username,
                  size: 32,
                  backgroundColor: primaryColor,
                );
              },
            ),
            SizedBox(width: 8),
            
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
                      SizedBox(width: 8),
                      Text(
                        DateFormatter.getRelativeTimeArabic(comment.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: secondaryTextColor,
                        ),
                      ),
                      Spacer(),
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
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit, color: Colors.blue, size: 16),
                                  SizedBox(width: 8),
                                  Text('تعديل', style: TextStyle(fontSize: 13)),
                                ],
                              ),
                            ),
                            PopupMenuItem(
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
                  SizedBox(height: 4),
                  Text(
                    comment.content,
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                    ),
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      // Like button with processing indicator
                   isProcessing
                          ? Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: PlantLoadingIndicator(),
                              ),
                            )
                          : InkWell(
                              onTap: () => _toggleCommentLike(comment),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                                      size: 16,
                                      color: isLiked ? primaryColor : secondaryTextColor,
                                    ),
                                    SizedBox(width: 4),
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
                      
                      // Like count
                      if (likeCount > 0) ...[
                        SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
  
  Widget _buildCommentInput(Color primaryColor, Color cardColor, Color textColor, bool isDarkMode) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(8),
          child: Row(
            children: [
              // User avatar
              UserAvatar(
                imageUrl: _profileImageUrl,
                username: _currentUsername,
                size: 32,
                backgroundColor: primaryColor,
              ),
              SizedBox(width: 8),
              
              // Comment input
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
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    style: TextStyle(color: textColor),
                    maxLines: null,
                    textDirection: TextDirection.rtl,
                  ),
                ),
              ),
              SizedBox(width: 8),
              
              // Send button
              _isSubmittingComment
                  ? Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: PlantLoadingIndicator(),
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