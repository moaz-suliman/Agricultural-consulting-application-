import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/user_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/file_service.dart' as app_file_service;
import 'package:green_land_firebase/ab_main_page_things/utils/date_formatter.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/comment_section.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/post_attachment_grid.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class DetailedPostPage extends StatefulWidget {
  final Post post;
  final bool isLiked;
  final bool isFollowing;
  final VoidCallback onPostUpdated;
  
  const DetailedPostPage({
    Key? key,
    required this.post,
    required this.isLiked,
    required this.isFollowing,
    required this.onPostUpdated,
  }) : super(key: key);

  @override
  _DetailedPostPageState createState() => _DetailedPostPageState();
}

class _DetailedPostPageState extends State<DetailedPostPage> {
  final PostService _postService = PostService();
  final UserService _userService = UserService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DefaultCacheManager _cacheManager = DefaultCacheManager();
  
  final ScrollController _scrollController = ScrollController();
  
  bool _isLiked = false;
  bool _isFollowing = false;
  bool _isLoading = false;
  bool _isDownloading = false;
  bool _showScrollButton = false;
  bool _isLikeProcessing = false;
  double _downloadProgress = 0.0;
  String _currentUsername = '';
  String? _userProfileImage;
  int _likeCount = 0;
  
  late Post _post;
  
  http.Client? _downloadClient;
  
  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _isFollowing = widget.isFollowing;
    
    _post = _createPostCopy(widget.post);
    _likeCount = _post.reactions['like'] ?? 0;
    
    _scrollController.addListener(_onScroll);
    
    _loadUserData();
    _fetchLatestData();
  }
  
  Post _createPostCopy(Post original) {
    return Post(
      id: original.id,
      username: original.username,
      content: original.content,
      reactions: Map<String, int>.from(original.reactions),
      userType: original.userType,
      userId: original.userId,
      imageUrl: original.imageUrl,
      isBold: original.isBold,
      isItalic: original.isItalic,
      userProfileImage: original.userProfileImage,
      createdAt: original.createdAt,
      commentCount: original.commentCount,
      ratingCount: original.ratingCount,
      rating: original.rating,
      userRating: original.userRating,
      hasUserCommented: original.hasUserCommented,
      comments: List<Comment>.from(original.comments),
      attachments: List<PostAttachment>.from(original.attachments),
    );
  }
  
  Future<void> _loadUserData() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      final userData = await _userService.getUserData(userId);
      
      if (!mounted) return;
      
      if (userData != null) {
        setState(() {
          _currentUsername = userData['username'] ?? '';
        });
      }
      
      final postUserData = await _userService.getUserData(_post.userId);
      
      if (!mounted) return;
      
      if (postUserData != null) {
        setState(() {
          _userProfileImage = postUserData['profileImageUrl'];
        });
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }
  
  Future<void> _fetchLatestData() async {
    if (!mounted) return;
    
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      
      final postDoc = await _firestore.collection('posts').doc(_post.id).get();
      
      if (!mounted) return;
      
      if (postDoc.exists) {
        final data = postDoc.data();
        if (data != null) {
          // Update like status and count
          final likes = data['reactions']?['like'] ?? 0;
          final likedUsers = List<String>.from(data['likedUsers'] ?? []);
          final isCurrentlyLiked = likedUsers.contains(userId);
          
          // Update rating data
          final double newRating = (data['rating'] ?? 0.0).toDouble();
          final int newRatingCount = data['ratingCount'] ?? 0;
          
          // Update comment count
          final int newCommentCount = data['commentCount'] ?? 0;
          
          setState(() {
            _likeCount = likes is int ? likes : 0;
            _isLiked = isCurrentlyLiked;
            _post.rating = newRating;
            _post.ratingCount = newRatingCount;
            _post.commentCount = newCommentCount;
          });
        }
      }
      
      // Refresh comments from subcollection
      try {
        final comments = await _postService.getComments(_post.id);
        if (mounted) {
          setState(() {
            _post.comments = comments;
          });
        }
      } catch (e) {
        debugPrint('Error refreshing comments: $e');
      }
      
      // Get user rating
      try {
        final userRatingDoc = await _firestore
            .collection('userRatings')
            .doc(userId)
            .collection('ratings')
            .doc(_post.id)
            .get();
            
        if (!mounted) return;
            
        if (userRatingDoc.exists) {
          final userRating = userRatingDoc.data()?['rating'];
          
          if (userRating != _post.userRating) {
            setState(() {
              _post.userRating = userRating;
            });
          }
        }
      } catch (e) {
        debugPrint('Error fetching user rating: $e');
      }
    } catch (e) {
      debugPrint('Error fetching post data: $e');
    }
  }
  
  @override
  void dispose() {
    _downloadClient?.close();
    _scrollController.dispose();
    
    // Return the updated post data
    if (mounted && Navigator.canPop(context)) {
      final Map<String, dynamic> result = {
        'postId': _post.id,
        'isLiked': _isLiked,
        'likeCount': _likeCount,
        'rating': _post.rating,
        'ratingCount': _post.ratingCount,
        'userRating': _post.userRating,
        'commentCount': _post.commentCount,
      };
      
      // Use WidgetsBinding to ensure this runs after the build cycle
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context, result);
        }
      });
    }
    
    super.dispose();
  }
  
  void _onScroll() {
    final shouldShowButton = _scrollController.offset >= 200;
    
    if (shouldShowButton != _showScrollButton) {
      setState(() {
        _showScrollButton = shouldShowButton;
      });
    }
  }
  
  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }
  
  Future<void> _toggleLike() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null || _isLikeProcessing) return;
    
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
          
          // Update local state
          if (mounted) {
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
          
          // Update local state
          if (mounted) {
            setState(() {
              _isLiked = true;
              _likeCount = currentLikes + 1;
            });
          }
          
          // Set flag to send notification (only when adding a like)
          // Don't send notification if user is liking their own post
          if (_post.userId != userId) {
            shouldSendNotification = true;
          }
        }
      });
      
      // Send notification after successful transaction (only for new likes)
      if (shouldSendNotification && _currentUsername.isNotEmpty) {
        try {
          await FirebaseFirestore.instance.collection('notifications').add({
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
          });
        } catch (notificationError) {
          // Don't fail the whole operation if notification fails
          debugPrint('Error sending like notification: $notificationError');
        }
      }
      
      widget.onPostUpdated();
      
    } catch (e) {
      debugPrint('Error toggling like: $e');
      
      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء تحديث الإعجاب'))
        );
        
        // Refresh the actual state from Firebase
        await _fetchLatestData();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLikeProcessing = false;
        });
      }
    }
  }
  
  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      )
    );
  }
  
  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).primaryColor,
      )
    );
  }
  
  Future<void> _toggleFollow() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    setState(() {
      _isFollowing = !_isFollowing;
    });
    
    try {
      await _userService.toggleFollowUser(_post.userId);
      
      // Send notification if user started following and it's not themselves
      if (_isFollowing && _post.userId != userId && _currentUsername.isNotEmpty) {
        _firestore.collection('notifications').add({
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
      
      widget.onPostUpdated();
    } catch (e) {
      // Revert UI change if operation failed
      setState(() {
        _isFollowing = !_isFollowing;
      });
      
      _showErrorSnackbar('حدث خطأ أثناء تحديث المتابعة');
      debugPrint('Error toggling follow: $e');
    }
  }
  
  void _navigateToUserProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UserProfilePage(
          userId: _post.userId,
          isCurrentUser: _post.userId == FirebaseAuth.instance.currentUser?.uid, 
          initialPostId: '',
        ),
      ),
    ).then((_) {
      widget.onPostUpdated();
    });
  }
  
  void _openRatingDialog() {
    int selectedRating = _post.userRating ?? 0;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
          title: Text(
            'قيم هذا المنشور',
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Text(
                'اختر عدد النجوم لتقييم هذا المنشور',
                textAlign: TextAlign.center,
                style: TextStyle(color: isDarkMode ? Colors.grey[400] : Colors.grey),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    icon: Icon(
                      i < selectedRating ? Icons.star : Icons.star_border,
                      color: i < selectedRating ? Colors.amber : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                      size: 32,
                    ),
                    onPressed: () {
                      setDialogState(() {
                        selectedRating = i + 1;
                      });
                    },
                  );
                }),
              ),
              const SizedBox(height: 8),
              Text(
                selectedRating > 0 ? '$selectedRating من 5 نجوم' : 'لم يتم التقييم بعد',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selectedRating > 0 ? primaryColor : (isDarkMode ? Colors.grey[400] : Colors.grey),
                ),
              ),
            ],
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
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
                Navigator.pop(context);
                await _ratePost(selectedRating);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
              ),
              child: const Text(
                'تأكيد',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Future<void> _ratePost(int rating) async {
    if (rating < 1 || rating > 5) {
      _showErrorSnackbar('قيمة التقييم يجب أن تكون بين 1 و 5');
      return;
    }
    
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Save the user's new rating
      final userRatingRef = _firestore
          .collection('userRatings')
          .doc(userId)
          .collection('ratings')
          .doc(_post.id);
      
      // Get previous rating if any
      final userRatingDoc = await userRatingRef.get();
      int? previousUserRatingValue;
      if (userRatingDoc.exists) {
        previousUserRatingValue = userRatingDoc.data()?['rating'];
      }
      
      // Save the user's new rating
      await userRatingRef.set({
        'rating': rating,
        'updatedAt': FieldValue.serverTimestamp()
      });
      
      // Get current post data for accurate calculations
      final postRef = _firestore.collection('posts').doc(_post.id);
      final postDoc = await postRef.get();
      final postData = postDoc.data() ?? {};
      
      int currentRatingCount = postData['ratingCount'] ?? 0;
      double currentRating = (postData['rating'] ?? 0.0).toDouble();
      double newAverage;
      int newCount = currentRatingCount;
      
      if (previousUserRatingValue != null) {
        // User is updating their rating
        double ratingSum = currentRating * currentRatingCount;
        ratingSum = ratingSum - previousUserRatingValue + rating;
        newAverage = currentRatingCount > 0 ? ratingSum / currentRatingCount : 0.0;
      } else {
        // This is a new rating
        double ratingSum = currentRating * currentRatingCount;
        ratingSum += rating;
        newCount = currentRatingCount + 1;
        newAverage = newCount > 0 ? ratingSum / newCount : 0.0;
      }
      
      // Update the post with new rating data
      await postRef.update({
        'rating': newAverage,
        'ratingCount': newCount
      });
      
      // Update local state
      setState(() {
        _post.rating = newAverage;
        _post.ratingCount = newCount;
        _post.userRating = rating;
      });
      
      // Send notification if rating another user's post
      if (_post.userId != userId && _currentUsername.isNotEmpty) {
        _firestore.collection('notifications').add({
          'type': 'rating',
          'senderId': userId,
          'senderName': _currentUsername,
          'recipientId': _post.userId,
          'postId': _post.id,
          'postTitle': _post.content.length > 50 ? _post.content.substring(0, 50) + '...' : _post.content,
          'title': 'تقييم جديد لمنشورك',
          'body': '$_currentUsername قام بتقييم منشورك',
          'rating': rating,
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false
        });
      }
      
      _showSuccessSnackbar('تم تقييم المنشور بـ $rating نجوم');
      widget.onPostUpdated();
      
      // Refresh rating data immediately
      await _fetchLatestData();
      
    } catch (e) {
      debugPrint("Error rating post: $e");
      _showErrorSnackbar("حدث خطأ أثناء تقييم المنشور");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  void _viewAttachment(PostAttachment attachment) {
    if (attachment.type == 'image') {
      _showImageViewer(attachment);
    } else {
      _showFileOptions(attachment);
    }
  }
  
  void _showImageViewer(PostAttachment attachment) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
            leading: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          backgroundColor: Colors.black,
          body: Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 3.0,
              child: CachedNetworkImage(
                imageUrl: attachment.url,
                placeholder: (context, url) => const Center(
                  child: CircularProgressIndicator(),
                ),
                errorWidget: (context, url, error) => const Icon(
                  Icons.error,
                  color: Colors.white,
                  size: 50,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  void _showFileOptions(PostAttachment attachment) {
    final bool isPdf = attachment.type.toLowerCase() == 'pdf';
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final primaryColor = Theme.of(context).primaryColor;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              attachment.name ?? 'ملف مرفق',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: textColor,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const Divider(),
          ListTile(
            leading: Icon(
              Icons.download,
              color: primaryColor,
            ),
            title: Text(
              'تحميل الملف',
              style: TextStyle(color: textColor),
            ),
            onTap: () async {
              Navigator.pop(context);
              await _downloadFile(attachment);
            },
          ),
          if (isPdf)
            ListTile(
              leading: Icon(
                Icons.remove_red_eye,
                color: primaryColor,
              ),
              title: Text(
                'عرض الملف',
                style: TextStyle(color: textColor),
              ),
              onTap: () async {
                Navigator.pop(context);
                await _viewPdfFile(attachment);
              },
            ),
          ListTile(
            leading: Icon(
              Icons.open_in_new,
              color: primaryColor,
            ),
            title: Text(
              'فتح بتطبيق خارجي',
              style: TextStyle(color: textColor),
            ),
            onTap: () async {
              Navigator.pop(context);
              await _openInExternalApp(attachment);
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.close,
              color: Colors.grey,
            ),
            title: Text(
              'إغلاق',
              style: TextStyle(color: textColor),
            ),
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
  
  Future<void> _viewPdfFile(PostAttachment attachment) async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Use Flutter Cache Manager instead of direct download
      final file = await _cacheManager.getSingleFile(attachment.url);
      
      if (!mounted) return;
      
      if (file == null) {
        _showErrorSnackbar('فشل تحميل ملف PDF');
        setState(() {
          _isLoading = false;
        });
        return;
      }
      
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(attachment.name ?? 'عارض PDF'),
              backgroundColor: Theme.of(context).primaryColor,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
            body: PDFView(
              filePath: file.path,
              enableSwipe: true,
              swipeHorizontal: false,
              autoSpacing: true,
              pageFling: true,
              pageSnap: true,
              defaultPage: 0,
              fitPolicy: FitPolicy.BOTH,
              preventLinkNavigation: false,
              onError: (error) {
                debugPrint('Error while opening PDF: $error');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('خطأ في فتح ملف PDF: $error'))
                );
              },
              onPageError: (page, error) {
                debugPrint('Error on page $page: $error');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('خطأ في صفحة $page: $error'))
                );
              },
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error viewing PDF: $e');
      _showErrorSnackbar('حدث خطأ أثناء عرض ملف PDF');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _openInExternalApp(PostAttachment attachment) async {
    try {
      final url = Uri.parse(attachment.url);
      final canLaunch = await canLaunchUrl(url);
      
      if (canLaunch) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        _showErrorSnackbar('لا يمكن فتح الملف بتطبيق خارجي');
      }
    } catch (e) {
      debugPrint('Error opening file in external app: $e');
      _showErrorSnackbar('حدث خطأ أثناء محاولة فتح الملف');
    }
  }
  
  Future<String?> _downloadFileToTemp(PostAttachment attachment) async {
    try {
      // Use Flutter Cache Manager instead of manual download
      final file = await _cacheManager.getSingleFile(attachment.url);
      return file.path;
    } catch (e) {
      debugPrint('Error downloading to temp: $e');
      return null;
    }
  }
  
  Future<void> _downloadFile(PostAttachment attachment) async {
    var status = await Permission.storage.request();
    if (!status.isGranted) {
      _showErrorSnackbar('يرجى منح إذن الوصول إلى التخزين لتنزيل الملفات');
      return;
    }
    
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });
    
    try {
      Directory? directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }
      
      if (directory == null) {
        throw Exception('لا يمكن تحديد مسار التنزيل');
      }
      
      final fileName = attachment.name ?? 'file_${DateTime.now().millisecondsSinceEpoch}.${attachment.type}';
      final filePath = '${directory.path}/$fileName';
      
      final file = File(filePath);
      
      _downloadClient?.close();
      _downloadClient = http.Client();
      
      final request = http.Request('GET', Uri.parse(attachment.url));
      final response = await _downloadClient!.send(request);
      
      final contentLength = response.contentLength ?? 0;
      int receivedBytes = 0;
      
      final List<int> bytes = [];
      
      response.stream.listen(
        (List<int> chunk) {
          bytes.addAll(chunk);
          receivedBytes += chunk.length;
          
          if (contentLength > 0 && mounted) {
            setState(() {
              _downloadProgress = receivedBytes / contentLength;
            });
          }
        },
        onDone: () async {
          await file.writeAsBytes(bytes);
          
          if (mounted) {
            setState(() {
              _isDownloading = false;
              _downloadClient = null;
            });
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم تنزيل الملف إلى: ${file.path}'),
                duration: const Duration(seconds: 5),
                action: SnackBarAction(
                  label: 'فتح',
                  onPressed: () async {
                    final url = Uri.file(file.path);
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url);
                    }
                  },
                ),
              )
            );
          }
        },
        onError: (e) {
          if (mounted) {
            setState(() {
              _isDownloading = false;
              _downloadClient = null;
            });
            _showErrorSnackbar('فشل تنزيل الملف: $e');
          }
        },
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('Error downloading file: $e');
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadClient = null;
        });
        _showErrorSnackbar('حدث خطأ أثناء تنزيل الملف');
      }
    }
  }
  
void _showEditPostDialog() {
  final TextEditingController contentController = TextEditingController(text: _post.content);
  bool isBold = _post.isBold;
  bool isItalic = _post.isItalic;
  List<PostAttachment> attachmentsToKeep = List<PostAttachment>.from(_post.attachments);
  List<File> newImageFiles = [];
  List<File> newDocumentFiles = [];
  bool isSubmitting = false;
  
  final isDarkMode = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = Theme.of(context).primaryColor;
  final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
  final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
  final textColor = isDarkMode ? Colors.white : Colors.black87;
  
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => StatefulBuilder(
      builder: (context, setModalState) => Container(
        height: MediaQuery.of(context).size.height * 0.9,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Header with drag handle - IMPROVED WITH FULL-WIDTH COLOR
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Drag handle
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const Text(
                        'تعديل المنشور',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      SizedBox(width: 24), // For balance
                    ],
                  ),
                ],
              ),
            ),
            
            // Content area (scrollable)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Formatting toolbar
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 3,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          // Bold
                          MaterialButton(
                            onPressed: () {
                              setModalState(() {
                                isBold = !isBold;
                              });
                            },
                            minWidth: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            color: isBold ? primaryColor.withOpacity(0.1) : null,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Icon(
                                Icons.format_bold,
                                color: isBold ? primaryColor : (isDarkMode ? Colors.white70 : Colors.grey[600]),
                              ),
                            ),
                          ),
                          
                          // Italic
                          MaterialButton(
                            onPressed: () {
                              setModalState(() {
                                isItalic = !isItalic;
                              });
                            },
                            minWidth: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            color: isItalic ? primaryColor.withOpacity(0.1) : null,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Icon(
                                Icons.format_italic,
                                color: isItalic ? primaryColor : (isDarkMode ? Colors.white70 : Colors.grey[600]),
                              ),
                            ),
                          ),
                          
                          // Divider
                          Container(
                            height: 24,
                            width: 1,
                            color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                          ),
                          
                          // Add image
                          MaterialButton(
                            onPressed: () async {
                              try {
                                final pickedFiles = await app_file_service.FileService.pickMultipleImages(allowMultiple: true);
                                if (pickedFiles.isNotEmpty) {
                                  setModalState(() {
                                    newImageFiles.addAll(pickedFiles);
                                  });
                                }
                              } catch (e) {
                                debugPrint('Error picking images: $e');
                              }
                            },
                            minWidth: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    color: isDarkMode ? Colors.white70 : Colors.grey[600],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'صورة',
                                    style: TextStyle(
                                      color: isDarkMode ? Colors.white70 : Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          
                          // Add file
                          MaterialButton(
                            onPressed: () async {
                              try {
                                final pickedFiles = await app_file_service.FileService.pickDocuments();
                                if (pickedFiles.isNotEmpty) {
                                  setModalState(() {
                                    newDocumentFiles.addAll(pickedFiles);
                                  });
                                }
                              } catch (e) {
                                debugPrint('Error picking documents: $e');
                              }
                            },
                            minWidth: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.attach_file,
                                    color: isDarkMode ? Colors.white70 : Colors.grey[600],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'ملف',
                                    style: TextStyle(
                                      color: isDarkMode ? Colors.white70 : Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Text input
                    Container(
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 3,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: contentController,
                        decoration: InputDecoration(
                          hintText: 'محتوى المنشور',
                          hintStyle: TextStyle(color: textColor.withOpacity(0.6)),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.transparent,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                        style: TextStyle(
                          color: textColor,
                          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                          fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
                        ),
                        maxLines: 5,
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Existing attachments
                    if (attachmentsToKeep.isNotEmpty) ...[
                      Text(
                        'الملفات المرفقة الحالية',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      
                      // Image attachments
                      if (attachmentsToKeep.any((att) => att.type == 'image')) ...[
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          children: attachmentsToKeep
                              .where((att) => att.type == 'image')
                              .map((attachment) {
                            return Stack(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    image: DecorationImage(
                                      image: CachedNetworkImageProvider(attachment.url),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 5,
                                  top: 5,
                                  child: GestureDetector(
                                    onTap: () {
                                      setModalState(() {
                                        attachmentsToKeep.remove(attachment);
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      
                      // Document attachments
                      ...attachmentsToKeep
                          .where((att) => att.type != 'image')
                          .map((attachment) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: app_file_service.FileService.getFileColor(attachment.type),
                              child: Icon(
                                app_file_service.FileService.getFileIcon(attachment.type),
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              attachment.name ?? 'ملف',
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, color: Colors.red, size: 18),
                              onPressed: () {
                                setModalState(() {
                                  attachmentsToKeep.remove(attachment);
                                });
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ],
                    
                    const SizedBox(height: 16),
                    
                    // New images
                    if (newImageFiles.isNotEmpty) ...[
                      Text(
                        'صور جديدة',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        children: List.generate(newImageFiles.length, (index) {
                          final file = newImageFiles[index];
                          return Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  image: DecorationImage(
                                    image: FileImage(file),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 5,
                                top: 5,
                                child: GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      newImageFiles.removeAt(index);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                    ],
                    
                    // New documents
                    if (newDocumentFiles.isNotEmpty) ...[
                      Text(
                        'ملفات جديدة',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      
                      ...List.generate(newDocumentFiles.length, (index) {
                        final file = newDocumentFiles[index];
                        final fileName = path.basename(file.path);
                        
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Colors.blue,
                              child: Icon(
                                Icons.insert_drive_file,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              fileName,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, color: Colors.red, size: 18),
                              onPressed: () {
                                setModalState(() {
                                  newDocumentFiles.removeAt(index);
                                });
                              },
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            
            // Action buttons
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              child: Row(
                children: [
                  // Cancel button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSubmitting ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: primaryColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'إلغاء',
                        style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(width: 12),
                  
                  // Save button
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              // Validate
                              if (contentController.text.trim().isEmpty &&
                                  attachmentsToKeep.isEmpty &&
                                  newImageFiles.isEmpty &&
                                  newDocumentFiles.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("المنشور يجب أن يحتوي على نص أو مرفقات")),
                                );
                                return;
                              }
                              
                              // Set submitting state
                              setModalState(() {
                                isSubmitting = true;
                              });
                              
                              try {
                                Navigator.pop(context);
                                
                                await _updatePost(
                                  contentController.text,
                                  isBold,
                                  isItalic,
                                  attachmentsToKeep,
                                  newImageFiles,
                                  newDocumentFiles,
                                );
                              } catch (e) {
                                debugPrint('Error updating post: $e');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("حدث خطأ أثناء تحديث المنشور")),
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: isSubmitting
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'حفظ التغييرات',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Future<void> _updatePost(
    String content,
    bool isBold,
    bool isItalic,
    List<PostAttachment> attachmentsToKeep,
    List<File> newImageFiles,
    List<File> newDocumentFiles
  ) async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Combine all new files
      final allNewFiles = <File>[];
      allNewFiles.addAll(newImageFiles);
      allNewFiles.addAll(newDocumentFiles);
      
      // Update the post
      final success = await _postService.updatePost(
        _post,
        newContent: content,
        isBold: isBold,
        isItalic: isItalic,
        newFiles: allNewFiles,
        attachmentsToKeep: attachmentsToKeep,
      );
      
      if (success) {
        // Update the local post data
        setState(() {
          _post.content = content;
          _post.isBold = isBold;
          _post.isItalic = isItalic;
          _post.attachments = List<PostAttachment>.from(attachmentsToKeep);
        });
        
        _showSuccessSnackbar("تم تحديث المنشور بنجاح");
        widget.onPostUpdated();
      } else {
        _showErrorSnackbar("فشل تحديث المنشور");
      }
    } catch (e) {
      debugPrint('Error updating post: $e');
      _showErrorSnackbar("حدث خطأ أثناء تحديث المنشور");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _confirmDeletePost() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'حذف المنشور',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: const Text(
          'هل أنت متأكد من رغبتك في حذف هذا المنشور؟ لا يمكن التراجع عن هذا الإجراء.',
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
            onPressed: () async {
              Navigator.pop(context);
              await _deletePost();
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

  Future<void> _deletePost() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      final success = await _postService.deletePost(_post.id);
      if (success) {
        widget.onPostUpdated();
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context, {'deleted': true});
        }
      } else {
        _showErrorSnackbar("فشل حذف المنشور");
      }
    } catch (e) {
      debugPrint('Error deleting post: $e');
      _showErrorSnackbar("حدث خطأ أثناء حذف المنشور");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showOptionsMenu() {
    final isMyPost = _post.userId == FirebaseAuth.instance.currentUser?.uid;
    
    showModalBottomSheet(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          if (isMyPost) ...[
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('تعديل المنشور'),
              onTap: () {
                Navigator.pop(context);
                _showEditPostDialog();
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
            leading: const Icon(Icons.share),
            title: const Text('مشاركة المنشور'),
            onTap: () {
              Navigator.pop(context);
              // Implement share functionality
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("سيتم تنفيذ مشاركة المنشور قريبًا"))
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.close),
            title: const Text('إغلاق'),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 0,
        title: const Text(
          'تفاصيل المنشور',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: _showOptionsMenu,
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : CustomScrollView(
                        controller: _scrollController,
                        slivers: [
                          // Post content
                          SliverToBoxAdapter(
                            child: _buildPostContent(primaryColor, cardColor!, textColor, secondaryTextColor!, isDarkMode),
                          ),
                          
                          // Comments Section
                          SliverFillRemaining(
                            child: CommentsSection(
                              post: _post,
                              onPostUpdated: () {
                                widget.onPostUpdated();
                                // Refresh data when comments are updated
                                _fetchLatestData();
                              },
                              onCommentUpdated: (Comment comment) {
                                setState(() {
                                  final commentIndex = _post.comments.indexWhere((c) => c.id == comment.id);
                                  if (commentIndex != -1) {
                                    _post.comments[commentIndex] = comment;
                                  }
                                });
                                // Refresh data when individual comment is updated
                                _fetchLatestData();
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
          
          // Download progress indicator
          if (_isDownloading)
            Container(
              color: Colors.black54,
              child: Center(
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'جاري تنزيل الملف...',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 16),
                        CircularProgressIndicator(
                          value: _downloadProgress > 0 ? _downloadProgress : null,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _downloadProgress > 0
                              ? '${(_downloadProgress * 100).toStringAsFixed(0)}%'
                              : 'جاري التحميل...',
                          style: const TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () {
                            _downloadClient?.close();
                            setState(() {
                              _isDownloading = false;
                              _downloadClient = null;
                            });
                          },
                          child: const Text('إلغاء'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          
          // Floating scroll to top button
          if (_showScrollButton)
            Positioned(
              right: 16,
              bottom: 96, // Above comment input
              child: FloatingActionButton(
                mini: true,
                onPressed: _scrollToTop,
                backgroundColor: primaryColor,
                child: const Icon(Icons.arrow_upward, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPostContent(Color primaryColor, Color cardColor, Color textColor, Color secondaryTextColor, bool isDarkMode) {
    return Card(
      margin: const EdgeInsets.all(12),
      elevation: 4,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Post user info
            Row(
              children: [
                // User profile image
                GestureDetector(
                  onTap: _navigateToUserProfile,
                  child: UserAvatar(
                    imageUrl: _userProfileImage,
                    username: _post.username,
                    size: 50,
                    borderColor: Colors.white,
                    borderWidth: 2,
                    backgroundColor: primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                
                // User info (name, type, time)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _post.username,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _post.userType,
                              style: TextStyle(
                                fontSize: 12,
                                color: primaryColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormatter.getRelativeTimeArabic(_post.createdAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Full post content
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey[800] : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _post.content,
                style: TextStyle(
                  fontSize: 16,
                  color: textColor,
                  fontWeight: _post.isBold ? FontWeight.bold : FontWeight.normal,
                  fontStyle: _post.isItalic ? FontStyle.italic : FontStyle.normal,
                ),
              ),
            ),
            
            // Attachments display
            if (_post.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الملفات المرفقة (${_post.attachments.length})',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    PostAttachmentGrid(
                      attachments: _post.attachments,
                      onAttachmentTap: _viewAttachment,
                      compact: false,
                    ),
                  ],
                ),
              ),
            
            // Post statistics
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Likes - using local _likeCount
                  Row(
                    children: [
                      Icon(
                        Icons.thumb_up,
                        size: 16,
                        color: secondaryTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$_likeCount إعجاب',
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  
                  // Comments count
                  Row(
                    children: [
                      Icon(
                        Icons.comment,
                        size: 16,
                        color: secondaryTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_post.commentCount ?? 0} تعليق',
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  
                  // Rating with count
                  Row(
                    children: [
                      Icon(
                        Icons.star,
                        size: 16,
                        color: _post.rating > 0 ? Colors.amber : secondaryTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_post.rating.toStringAsFixed(1)} (${_post.ratingCount ?? 0})',
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            const Divider(),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Like button with loading state
                _isLikeProcessing
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'إعجاب',
                              style: TextStyle(
                                color: secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      )
                    : TextButton.icon(
                        onPressed: _toggleLike,
                        icon: Icon(
                          _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                          color: _isLiked ? primaryColor : secondaryTextColor,
                          size: 20,
                        ),
                        label: Text(
                          'إعجاب',
                          style: TextStyle(
                            color: _isLiked ? primaryColor : secondaryTextColor,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        ),
                      ),
                // Rate button
                TextButton.icon(
                  onPressed: _openRatingDialog,
                  icon: Icon(
                    _post.userRating != null ? Icons.star : Icons.star_outline,
                    color: _post.userRating != null ? Colors.amber : secondaryTextColor,
                    size: 20,
                  ),
                  label: Text(
                    'تقييم',
                    style: TextStyle(
                      color: _post.userRating != null ? Colors.amber : secondaryTextColor,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}