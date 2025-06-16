import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/ab_main_page_things/models/comment.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/post_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/user_service.dart';
import 'package:green_land_firebase/ab_main_page_things/services/file_service.dart';
import 'package:green_land_firebase/ab_main_page_things/utils/date_formatter.dart';
import 'package:green_land_firebase/ab_main_page_things/utils/image_helper.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/comment_section.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/user_avatar.dart';
import 'package:green_land_firebase/ab_main_page_things/wedgit/post_attachment_grid.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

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
  final ScrollController _scrollController = ScrollController();
  
  bool _isLiked = false;
  bool _isFollowing = false;
  bool _isLoading = false;
  bool _isDownloading = false;
  bool _showScrollButton = false;
  double _downloadProgress = 0.0;
  late Post _post;
  String _currentUsername = '';
  
  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _isFollowing = widget.isFollowing;
    _loadCurrentUsername();
    
    // Create a copy of the post for local state management
    _post = Post(
      id: widget.post.id,
      username: widget.post.username,
      content: widget.post.content,
      reactions: Map<String, int>.from(widget.post.reactions),
      userType: widget.post.userType,
      userId: widget.post.userId,
      imageUrl: widget.post.imageUrl,
      isBold: widget.post.isBold,
      isItalic: widget.post.isItalic,
      userProfileImage: widget.post.userProfileImage,
      createdAt: widget.post.createdAt,
      commentCount: widget.post.commentCount,
      ratingCount: widget.post.ratingCount,
      rating: widget.post.rating,
      userRating: widget.post.userRating,
      hasUserCommented: widget.post.hasUserCommented,
      comments: List<Comment>.from(widget.post.comments),
      attachments: List<PostAttachment>.from(widget.post.attachments),
    );
    
    _scrollController.addListener(_onScroll);
    
    // Fetch the latest rating data for this post
    _fetchLatestRatingData();
  }
  
  // Add this method to fetch the latest rating data
  Future<void> _fetchLatestRatingData() async {
    try {
      final postDoc = await _firestore.collection('posts').doc(_post.id).get();
      final data = postDoc.data();
      
      if (data != null && mounted) {
        setState(() {
          _post.rating = (data['rating'] ?? 0.0).toDouble();
          _post.ratingCount = data['ratingCount'] ?? 0;
        });
      }
      
      // Also fetch user's own rating if any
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
            _post.userRating = userRatingDoc.data()?['rating'];
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching latest rating data: $e');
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
  

@override
void dispose() {
  // Close the scroll controller
  _scrollController.dispose();
  
  // Return updated like state when closing the page
  if (mounted && Navigator.canPop(context)) {
    Navigator.pop(context, {
      'postId': _post.id,
      'isLiked': _isLiked,
      'likeCount': _post.reactions["like"] ?? 0
    });
  }
  
  super.dispose();
}
  
  void _onScroll() {
    if (_scrollController.offset >= 200) {
      if (!_showScrollButton) {
        setState(() {
          _showScrollButton = true;
        });
      }
    } else {
      if (_showScrollButton) {
        setState(() {
          _showScrollButton = false;
        });
      }
    }
  }
  
  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }
  
Future<void> _toggleLike() async {
  final userId = FirebaseAuth.instance.currentUser?.uid;
  if (userId == null) return;
  
  // Update UI immediately for better user experience
  setState(() {
    _isLiked = !_isLiked;
    if (_isLiked) {
      _post.reactions["like"] = (_post.reactions["like"] ?? 0) + 1;
    } else {
      _post.reactions["like"] = (_post.reactions["like"] ?? 0) - 1;
    }
  });
  
  try {
    // Make sure to use the correct Post object
    final result = await _postService.toggleLikePost(_post);
    
    // If result doesn't match our UI state, revert back
    if (result != _isLiked && mounted) {
      setState(() {
        _isLiked = result;
        // Revert the count based on actual state
        if (result) {
          _post.reactions["like"] = (_post.reactions["like"] ?? 0) + 1;
        } else {
          _post.reactions["like"] = (_post.reactions["like"] ?? 0) - 1;
        }
      });
    }
    
    // Send notification if post is liked and it's not the user's own post
    if (_isLiked && _post.userId != userId) {
      // Add notification to Firebase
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
    
    widget.onPostUpdated();
  } catch (e) {
    // Revert UI change if operation failed
    if (mounted) {
      setState(() {
        _isLiked = !_isLiked;
        // Revert the count
        if (_isLiked) {
          _post.reactions["like"] = (_post.reactions["like"] ?? 0) - 1;
        } else {
          _post.reactions["like"] = (_post.reactions["like"] ?? 0) + 1;
        }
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
      
      // If result doesn't match our UI state, revert back
      if (result != _isFollowing && mounted) {
        setState(() {
          _isFollowing = result;
        });
      }
      
      // Send notification if user started following and it's not themselves
      if (_isFollowing && _post.userId != userId) {
        // Add notification to Firebase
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
      // Refresh data when returning from profile page
      widget.onPostUpdated();
    });
  }
  
  void _openRatingDialog() {
    // Initialize with user's existing rating or 0 if none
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
              SizedBox(height: 8),
              Text(
                'اختر عدد النجوم لتقييم هذا المنشور',
                textAlign: TextAlign.center,
                style: TextStyle(color: isDarkMode ? Colors.grey[400] : Colors.grey),
              ),
              SizedBox(height: 16),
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
              SizedBox(height: 8),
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
                Navigator.pop(context);
                await _ratePost(selectedRating);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
              ),
              child: Text(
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
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // First, store the user's rating in a userRatings collection
      final userRatingRef = _firestore
          .collection('userRatings')
          .doc(userId)
          .collection('ratings')
          .doc(_post.id);
      
      // Get previous rating if any
      final userRatingDoc = await userRatingRef.get();
      int? previousRating;
      if (userRatingDoc.exists) {
        previousRating = userRatingDoc.data()?['rating'];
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
      
      if (previousRating != null) {
        // User is updating their rating
        // Calculate current sum of all ratings
        double ratingSum = currentRating * currentRatingCount;
        
        // Subtract old rating and add new one
        ratingSum = ratingSum - previousRating + rating;
        
        // Calculate new average
        newAverage = currentRatingCount > 0 ? ratingSum / currentRatingCount : 0.0;
      } else {
        // This is a new rating
        // Calculate current sum
        double ratingSum = currentRating * currentRatingCount;
        
        // Add new rating
        ratingSum += rating;
        
        // Increment the count
        newCount = currentRatingCount + 1;
        
        // Calculate new average
        newAverage = newCount > 0 ? ratingSum / newCount : 0.0;
      }
      
      // Update the post with new rating data
      await postRef.update({
        'rating': newAverage,
        'ratingCount': newCount
      });
      
      // IMPORTANT: Update local state to reflect changes immediately
      setState(() {
        _post.userRating = rating;
        _post.rating = newAverage;
        _post.ratingCount = newCount;
      });
      
      // Send notification if rating another user's post
      if (_post.userId != userId) {
        await _firestore.collection('notifications').add({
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
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تقييم المنشور بـ $rating نجوم'),
          backgroundColor: Theme.of(context).primaryColor,
        ),
      );
      
      widget.onPostUpdated();
    } catch (e) {
      debugPrint("Error rating post: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("حدث خطأ أثناء تقييم المنشور"),
          backgroundColor: Colors.red,
        )
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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
            iconTheme: IconThemeData(color: Colors.white),
            leading: IconButton(
              icon: Icon(Icons.close),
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
                placeholder: (context, url) =>PlantLoadingIndicator(),
                errorWidget: (context, url, error) => Icon(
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
    
    showModalBottomSheet(
      context: context,
      backgroundColor: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.all(16),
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
          Divider(),
          ListTile(
            leading: Icon(
              Icons.download,
              color: Theme.of(context).primaryColor,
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
                color: Theme.of(context).primaryColor,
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
              color: Theme.of(context).primaryColor,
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
            leading: Icon(
              Icons.close,
              color: Colors.grey,
            ),
            title: Text(
              'إغلاق',
              style: TextStyle(color: textColor),
            ),
            onTap: () => Navigator.pop(context),
          ),
          SizedBox(height: 8),
        ],
      ),
    );
  }
  
  // New method to view PDF file within the app
  Future<void> _viewPdfFile(PostAttachment attachment) async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Download the PDF to a temporary file
      final tempFile = await _downloadFileToTemp(attachment);
      if (tempFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل تحميل ملف PDF'))
        );
        return;
      }
      
      // Open the PDF viewer
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(attachment.name ?? 'عارض PDF'),
              backgroundColor: Theme.of(context).primaryColor,
              iconTheme: IconThemeData(color: Colors.white),
            ),
            body: PDFView(
              filePath: tempFile,
              enableSwipe: true,
              swipeHorizontal: false,
              autoSpacing: true,
              pageFling: true,
              pageSnap: true,
              defaultPage: 0,
              fitPolicy: FitPolicy.BOTH,
              preventLinkNavigation: false,
              onError: (error) {
                print('Error while opening PDF: $error');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('خطأ في فتح ملف PDF: $error'))
                );
              },
              onPageError: (page, error) {
                print('Error on page $page: $error');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('خطأ في صفحة $page: $error'))
                );
              },
            ),
          ),
        ),
      );
    } catch (e) {
      print('Error viewing PDF: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء عرض ملف PDF'))
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  // Open file in external app
  Future<void> _openInExternalApp(PostAttachment attachment) async {
    try {
      final url = Uri.parse(attachment.url);
      final canLaunch = await canLaunchUrl(url);
      
      if (canLaunch) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لا يمكن فتح الملف بتطبيق خارجي'))
        );
      }
    } catch (e) {
      print('Error opening file in external app: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء محاولة فتح الملف'))
      );
    }
  }
  
  // Download file to temporary directory
  Future<String?> _downloadFileToTemp(PostAttachment attachment) async {
    try {
      // Get temp directory
      final directory = await getTemporaryDirectory();
      final fileName = attachment.name ?? 'temp_file_${DateTime.now().millisecondsSinceEpoch}.${attachment.type}';
      final filePath = '${directory.path}/$fileName';
      
      // Check if file already exists
      final file = File(filePath);
      if (await file.exists()) {
        return filePath;
      }
      
      // Download file
      final response = await http.get(Uri.parse(attachment.url));
      await file.writeAsBytes(response.bodyBytes);
      
      return filePath;
    } catch (e) {
      print('Error downloading to temp: $e');
      return null;
    }
  }
  
  // Download file to device's download folder
  Future<void> _downloadFile(PostAttachment attachment) async {
    // Request storage permission
    var status = await Permission.storage.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('يرجى منح إذن الوصول إلى التخزين لتنزيل الملفات'))
      );
      return;
    }
    
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });
    
    try {
      // Get appropriate download directory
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
      
      // Create a unique filename
      final fileName = attachment.name ?? 'file_${DateTime.now().millisecondsSinceEpoch}.${attachment.type}';
      final filePath = '${directory.path}/$fileName';
      
      // Create a file to write
      final file = File(filePath);
      
      // Download with progress
      final request = http.Request('GET', Uri.parse(attachment.url));
      final response = await request.send();
      
      final contentLength = response.contentLength ?? 0;
      int receivedBytes = 0;
      
      final List<int> bytes = [];
      response.stream.listen(
        (List<int> chunk) {
          bytes.addAll(chunk);
          receivedBytes += chunk.length;
          
          // Update progress
          if (contentLength > 0 && mounted) {
            setState(() {
              _downloadProgress = receivedBytes / contentLength;
            });
          }
        },
        onDone: () async {
          // Write file
          await file.writeAsBytes(bytes);
          
          if (mounted) {
            setState(() {
              _isDownloading = false;
            });
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم تنزيل الملف إلى: ${file.path}'),
                duration: Duration(seconds: 5),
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
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('فشل تنزيل الملف: $e'))
            );
          }
        },
        cancelOnError: true,
      );
    } catch (e) {
      print('Error downloading file: $e');
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء تنزيل الملف: $e'))
        );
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
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            'تعديل المنشور',
            style: TextStyle(
              color: Theme.of(context).primaryColor,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Text formatting toolbar
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.format_bold,
                        color: isBold ? Theme.of(context).primaryColor : Colors.grey,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          isBold = !isBold;
                        });
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.format_italic,
                        color: isItalic ? Theme.of(context).primaryColor : Colors.grey,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          isItalic = !isItalic;
                        });
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.image,
                        color: Theme.of(context).primaryColor,
                      ),
                      onPressed: () async {
                        final pickedFiles = await FileService.pickMultipleImages(allowMultiple: true);
                        if (pickedFiles.isNotEmpty) {
                          setDialogState(() {
                            newImageFiles.addAll(pickedFiles);
                          });
                        }
                      },
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.attach_file,
                        color: Theme.of(context).primaryColor,
                      ),
                      onPressed: () async {
                        final pickedFiles = await FileService.pickDocuments();
                        if (pickedFiles.isNotEmpty) {
                          setDialogState(() {
                            newDocumentFiles.addAll(pickedFiles);
                          });
                        }
                      },
                    ),
                  ],
                ),
                SizedBox(height: 8),
                TextField(
                  controller: contentController,
                  decoration: InputDecoration(
                    hintText: 'محتوى المنشور',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  style: TextStyle(
                    fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                    fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
                
                // Existing Attachments
                if (attachmentsToKeep.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 12),
                      Text('الملفات المرفقة الحالية:', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Container(
                        constraints: BoxConstraints(maxHeight: 200),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: attachmentsToKeep.length,
                          itemBuilder: (context, index) {
                            final attachment = attachmentsToKeep[index];
                            
                            if (attachment.type == 'image') {
                              return Stack(
                                children: [
                                  Container(
                                    height: 100,
                                    margin: EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      image: DecorationImage(
                                        image: NetworkImage(attachment.url),
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () {
                                        setDialogState(() {
                                          attachmentsToKeep.removeAt(index);
                                        });
                                      },
                                      child: Container(
                                        padding: EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.close,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            } else {
                              return Card(
                                margin: EdgeInsets.only(bottom: 4),
                                child: ListTile(
                                  leading: Icon(
                                    FileService.getFileIcon(attachment.type),
                                    color: FileService.getFileColor(attachment.type),
                                  ),
                                  title: Text(
                                    attachment.name ?? 'File',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(Icons.close, color: Colors.red),
                                    onPressed: () {
                                      setDialogState(() {
                                        attachmentsToKeep.removeAt(index);
                                      });
                                    },
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                
                // New Image Files
                if (newImageFiles.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 12),
                      Text('صور جديدة:', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Container(
                        height: 100,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: newImageFiles.length,
                          itemBuilder: (context, index) {
                            return Stack(
                              children: [
                                Container(
                                  width: 100,
                                  margin: EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    image: DecorationImage(
                                      image: FileImage(newImageFiles[index]),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 12,
                                  child: GestureDetector(
                                    onTap: () {
                                      setDialogState(() {
                                        newImageFiles.removeAt(index);
                                      });
                                    },
                                    child: Container(
                                      padding: EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                
                // New Document Files
                if (newDocumentFiles.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 12),
                      Text('ملفات جديدة:', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Container(
                        constraints: BoxConstraints(maxHeight: 150),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: newDocumentFiles.length,
                          itemBuilder: (context, index) {
                            final file = newDocumentFiles[index];
                            final fileName = path.basename(file.path);
                            final fileSize = file.lengthSync();
                            
                            return Card(
                              margin: EdgeInsets.only(bottom: 4),
                              child: ListTile(
                                leading: Icon(Icons.insert_drive_file),
                                title: Text(
                                  fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  _formatFileSize(fileSize),
                                  style: TextStyle(fontSize: 12),
                                ),
                                trailing: IconButton(
                                  icon: Icon(Icons.close, color: Colors.red),
                                  onPressed: () {
                                    setDialogState(() {
                                      newDocumentFiles.removeAt(index);
                                    });
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
              ],
            ),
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
                Navigator.pop(context);
                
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
                    newContent: contentController.text,
                    isBold: isBold,
                    isItalic: isItalic,
                    newFiles: allNewFiles,
                    attachmentsToKeep: attachmentsToKeep,
                  );
                  
                  if (success) {
                    // Update the local post data
                    setState(() {
                      _post.content = contentController.text;
                      _post.isBold = isBold;
                      _post.isItalic = isItalic;
                    });
                    
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("تم تحديث المنشور بنجاح"))
                    );
                    
                    widget.onPostUpdated();
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("فشل تحديث المنشور"))
                    );
                  }
                } catch (e) {
                  debugPrint('Error updating post: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("حدث خطأ أثناء تحديث المنشور"))
                  );
                } finally {
                  if (mounted) {
                    setState(() {
                      _isLoading = false;
                    });
                  }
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
      ),
    );
  }
  
  void _confirmDeletePost() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'حذف المنشور',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في حذف هذا المنشور؟ لا يمكن التراجع عن هذا الإجراء.',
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
            onPressed: () async {
              Navigator.pop(context);
              setState(() {
                _isLoading = true;
              });
              
              try {
                final success = await _postService.deletePost(_post.id);
                if (success) {
                  widget.onPostUpdated();
                  Navigator.pop(context); // Return to previous screen
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("فشل حذف المنشور"))
                  );
                }
              } catch (e) {
                debugPrint('Error deleting post: $e');
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("حدث خطأ أثناء حذف المنشور"))
                );
              } finally {
                if (mounted) {
                  setState(() {
                    _isLoading = false;
                  });
                }
              }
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
  
  void _showOptionsMenu() {
    final isMyPost = _post.userId == FirebaseAuth.instance.currentUser?.uid;
    
    showModalBottomSheet(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          if (isMyPost) ...[
            ListTile(
              leading: Icon(Icons.edit),
              title: Text('تعديل المنشور'),
              onTap: () {
                Navigator.pop(context);
                _showEditPostDialog();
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
            leading: Icon(Icons.share),
            title: Text('مشاركة المنشور'),
            onTap: () {
              Navigator.pop(context);
              // Implement share functionality
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("سيتم تنفيذ مشاركة المنشور قريبًا"))
              );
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
        title: Text(
          'تفاصيل المنشور',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.more_vert, color: Colors.white),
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
                    ? Center(child: PlantLoadingIndicator(),)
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
                              onPostUpdated: widget.onPostUpdated,
                              onCommentUpdated: (Comment comment) {
                                // Update local post state when comment is updated
                                setState(() {
                                  final commentIndex = _post.comments.indexWhere((c) => c.id == comment.id);
                                  if (commentIndex != -1) {
                                    _post.comments[commentIndex] = comment;
                                  }
                                });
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
                    padding: EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'جاري تنزيل الملف...',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 16),
                        CircularProgressIndicator(
                          value: _downloadProgress > 0 ? _downloadProgress : null,
                          valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                        ),
                        SizedBox(height: 8),
                        Text(
                          _downloadProgress > 0
                              ? '${(_downloadProgress * 100).toStringAsFixed(0)}%'
                              : 'جاري التحميل...',
                          style: TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                        SizedBox(height: 16),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isDownloading = false;
                            });
                          },
                          child: Text('إلغاء'),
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
                child: Icon(Icons.arrow_upward, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
  
  Widget _buildPostContent(Color primaryColor, Color cardColor, Color textColor, Color secondaryTextColor, bool isDarkMode) {
    return Card(
      margin: EdgeInsets.all(12),
      elevation: 4,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Post user info
            Row(
              children: [
                // User profile image - using the custom UserAvatar widget
                GestureDetector(
                  onTap: _navigateToUserProfile,
                  child: StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(_post.userId)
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
                        username: _post.username,
                        size: 50,
                        borderColor: Colors.white,
                        borderWidth: 2,
                        backgroundColor: primaryColor,
                      );
                    },
                  ),
                ),
                SizedBox(width: 12),
                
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
                      SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                          SizedBox(width: 8),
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
            SizedBox(height: 16),
            
            // Full post content
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16),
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
                padding: EdgeInsets.only(top: 16),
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
                    SizedBox(height: 8),
                    PostAttachmentGrid(
                      attachments: _post.attachments,
                      onAttachmentTap: _viewAttachment,
                      compact: false, // Show full view in detailed page
                    ),
                  ],
                ),
              ),
            
            // Post statistics
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Likes
                  Row(
                    children: [
                      Icon(
                        Icons.thumb_up,
                        size: 16,
                        color: secondaryTextColor,
                      ),
                      SizedBox(width: 4),
                      Text(
                        '${_post.reactions["like"] ?? 0} إعجاب',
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
                  
                  // Rating with count - Updated to show count
                  Row(
                    children: [
                      Icon(
                        Icons.star,
                        size: 16,
                        color: _post.rating > 0 ? Colors.amber : secondaryTextColor,
                      ),
                      SizedBox(width: 4),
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
            
            Divider(),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Like button
                TextButton.icon(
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
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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