import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/ab_main_page_things/models/post.dart';
import 'package:green_land_firebase/ab_main_page_things/services/file_service.dart';
import 'package:green_land_firebase/services/notification_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:path/path.dart' as path;
import '../models/post.dart';

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({Key? key}) : super(key: key);

  @override
  _CreatePostPageState createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final TextEditingController _contentController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  
  bool _isBold = false;
  bool _isItalic = false;
  bool _isSubmitting = false;
  List<File> _imageFiles = [];
  List<File> _fileAttachments = [];
  
  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }
  
  // Pick multiple images
  Future<void> _pickImages() async {
    final ImagePicker _picker = ImagePicker();
    
    try {
      // Pick multiple images
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        maxWidth: 1000,
        maxHeight: 1000,
        imageQuality: 85,
      );
      
      if (pickedFiles.isNotEmpty) {
        setState(() {
          _imageFiles.addAll(pickedFiles.map((file) => File(file.path)));
        });
      }
    } catch (e) {
      print("Error picking images: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("حدث خطأ أثناء اختيار الصور"))
      );
    }
  }
  
  // Pick multiple files
  Future<void> _pickFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true, // Allow multiple files
      );
      
      if (result != null && result.files.isNotEmpty) {
        for (var file in result.files) {
          if (file.path != null) {
            // Check file size (limit to 10MB per file)
            final fileSize = File(file.path!).lengthSync();
            if (fileSize > 10 * 1024 * 1024) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("الملف ${file.name} كبير جدًا. الحد الأقصى هو 10 ميغابايت"))
              );
              continue;
            }
            
            setState(() {
              _fileAttachments.add(File(file.path!));
            });
          }
        }
      }
    } catch (e) {
      print("Error picking files: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("حدث خطأ أثناء اختيار الملفات"))
      );
    }
  }
  
  void _removeImage(int index) {
    setState(() {
      _imageFiles.removeAt(index);
    });
  }
  
  void _removeFile(int index) {
    setState(() {
      _fileAttachments.removeAt(index);
    });
  }
  
  Future<String?> _uploadToImgBB(File file) async {
    try {
      print("Starting file upload to ImgBB...");
      final String apiKey = 'b2bd3e6640345175405d92f6162ef07c';
      
      // Create multipart request
      var request = http.MultipartRequest(
        'POST', 
        Uri.parse('https://api.imgbb.com/1/upload?key=$apiKey')
      );
      
      // Add file to request
      request.files.add(
        await http.MultipartFile.fromPath(
          'image', 
          file.path
        )
      );
      
      // Send request
      var response = await request.send();
      
      // Get response
      var responseData = await response.stream.toBytes();
      var responseString = String.fromCharCodes(responseData);
      var jsonData = json.decode(responseString);
      
      // Check if upload was successful
      if (response.statusCode == 200 && jsonData['success'] == true) {
        print("Upload successful: ${jsonData['data']['url']}");
        return jsonData['data']['url'];
      } else {
        print("Upload failed: ${jsonData['error'] ?? 'Unknown error'}");
        throw Exception('Failed to upload file: ${jsonData['error']['message']}');
      }
    } catch (e) {
      print("Error uploading to ImgBB: $e");
      return null;
    }
  }
  
  // Get followers count for the current user
  Future<int> _getFollowersCount(String userId) async {
    try {
      final followersSnapshot = await _firestore
          .collection('following')
          .where('followedId', isEqualTo: userId)
          .get();
      
      return followersSnapshot.docs.length;
    } catch (e) {
      print("Error getting followers count: $e");
      return 0;
    }
  }

Future<void> _submitPost() async {
  if (_contentController.text.trim().isEmpty && _imageFiles.isEmpty && _fileAttachments.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("يرجى إدخال محتوى أو صورة أو ملف للمنشور"))
    );
    return;
  }
  
  setState(() {
    _isSubmitting = true;
  });
  
  try {
    // Get current user ID
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("يجب تسجيل الدخول لإضافة منشور"))
      );
      setState(() {
        _isSubmitting = false;
      });
      return;
    }
    
    // Process attachments...
    List<PostAttachment> attachments = [];
    
    // Upload images
    for (var i = 0; i < _imageFiles.length; i++) {
      final imageUrl = await _uploadToImgBB(_imageFiles[i]);
      if (imageUrl != null) {
        attachments.add(PostAttachment(
          url: imageUrl,
          type: 'image',
          name: path.basename(_imageFiles[i].path),
          size: _imageFiles[i].lengthSync(),
        ));
      }
    }
    
    // Upload files
    for (var file in _fileAttachments) {
      final fileUrl = await _uploadToImgBB(file);
      if (fileUrl != null) {
        attachments.add(PostAttachment(
          url: fileUrl,
          type: _getFileType(path.extension(file.path)),
          name: path.basename(file.path),
          size: file.lengthSync(),
        ));
      }
    }
    
    // Get user info
    String username = '';
    String userType = 'user';
    String? profileImageUrl;
    
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists && userDoc.data() != null) {
        final userData = userDoc.data()!;
        username = userData['username'] ?? '';
        userType = userData['userType'] ?? userData['role'] ?? 'user';
        profileImageUrl = userData['profileImageUrl'];
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
    
    // Set main image URL
    String mainImageUrl = '';
    if (attachments.isNotEmpty && attachments[0].type == 'image') {
      mainImageUrl = attachments[0].url;
    }
    
    // Create post data
    final postData = {
      'username': username,
      'content': _contentController.text,
      'reactions': {'like': 0},
      'createdAt': FieldValue.serverTimestamp(),
      'rating': 0.0,
      'userType': userType,
      'userId': userId,
      'imageUrl': mainImageUrl,
      'attachments': attachments.map((a) => a.toMap()).toList(),
      'isBold': _isBold,
      'isItalic': _isItalic,
      'userProfileImage': profileImageUrl,
      'commentCount': 0,
      'ratingCount': 0,
    };
    
    // Add post to Firestore
    print("Creating post document in Firestore...");
    DocumentReference docRef = await _firestore.collection('posts').add(postData);
    print("Post created with ID: ${docRef.id}");
    
    // DIRECT APPROACH: Create notifications in this method to ensure they work
    try {
      print("Sending notifications directly...");
      
      // Get user's followers
      final userDoc = await _firestore.collection('users').doc(userId).get();
      
      // Check if user has followers in their user document
      final List<dynamic> followers = userDoc.data()?['followers'] ?? [];
      
      if (followers.isNotEmpty) {
        print("Found ${followers.length} followers in user document");
        
        // Process each follower
        for (var followerId in followers) {
          if (followerId == userId) continue; // Skip self
          
          // Create notification directly
          await _firestore.collection('notifications').add({
            'id': '${DateTime.now().millisecondsSinceEpoch}_${followerId}_post',
            'title': 'منشور جديد',
            'body': '$username نشر منشورًا جديدًا: ${_contentController.text.substring(0, _contentController.text.length > 50 ? 50 : _contentController.text.length)}',
            'type': 'new_post',
            'isRead': false,
            'timestamp': FieldValue.serverTimestamp(),
            'createdAt': FieldValue.serverTimestamp(),
            'recipientId': followerId,
            'senderId': userId,
            'senderName': username,
            'senderProfileImage': profileImageUrl,
            'actionData': docRef.id,
            'actionUserId': userId,
            'postId': docRef.id
          });
          
          print("Created notification for follower: $followerId");
        }
      } else {
        // Try finding followers in the following collection as a backup
        print("Checking following collection for followers...");
        final followingSnapshot = await _firestore
            .collection('following')
            .where('followedId', isEqualTo: userId)
            .get();
        
        if (followingSnapshot.docs.isNotEmpty) {
          print("Found ${followingSnapshot.docs.length} followers in following collection");
          
          // Process each follower
          for (var doc in followingSnapshot.docs) {
            final followerId = doc.data()['followerId'];
            if (followerId == userId) continue; // Skip self
            
            // Create notification directly
            await _firestore.collection('notifications').add({
              'id': '${DateTime.now().millisecondsSinceEpoch}_${followerId}_post',
              'title': 'منشور جديد',
              'body': '$username نشر منشورًا جديدًا: ${_contentController.text.substring(0, _contentController.text.length > 50 ? 50 : _contentController.text.length)}',
              'type': 'new_post',
              'isRead': false,
              'timestamp': FieldValue.serverTimestamp(),
              'createdAt': FieldValue.serverTimestamp(),
              'recipientId': followerId,
              'senderId': userId,
              'senderName': username,
              'senderProfileImage': profileImageUrl,
              'actionData': docRef.id,
              'actionUserId': userId,
              'postId': docRef.id
            });
            
            print("Created notification for follower: $followerId");
          }
        } else {
          print("No followers found");
        }
      }
    } catch (notificationError) {
      print("Error creating notifications directly: $notificationError");
    }
    
    // Navigate back
    Navigator.pop(context, {
      'content': _contentController.text,
      'imageUrl': mainImageUrl,
      'attachments': attachments,
      'isBold': _isBold,
      'isItalic': _isItalic,
    });
    
  } catch (e) {
    print("Error creating post: $e");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("حدث خطأ أثناء إضافة المنشور"))
    );
    setState(() {
      _isSubmitting = false;
    });
  }
}

  String _getFileType(String extension) {
    extension = extension.toLowerCase();
    
    if (['.jpg', '.jpeg', '.png', '.gif', '.webp'].contains(extension)) {
      return 'image';
    } else if (['.pdf'].contains(extension)) {
      return 'pdf';
    } else if (['.doc', '.docx'].contains(extension)) {
      return 'doc';
    } else if (['.xls', '.xlsx'].contains(extension)) {
      return 'spreadsheet';
    } else if (['.ppt', '.pptx'].contains(extension)) {
      return 'presentation';
    } else if (['.mp4', '.mov', '.avi'].contains(extension)) {
      return 'video';
    } else if (['.mp3', '.wav'].contains(extension)) {
      return 'audio';
    } else {
      return 'file';
    }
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
    final textColor = isDarkMode ? Colors.white : Colors.black;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'إنشاء منشور جديد',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : _submitPost,
            child: _isSubmitting 
              ? SizedBox(
                  width: 20, 
                  height: 20, 
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    strokeWidth: 2.0,
                  ),
                )
              : Text(
                  'نشر',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User info - Streamed from Firestore
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(_auth.currentUser?.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                String username = 'مستخدم';
                String? profileImageUrl;
                
                if (snapshot.hasData && snapshot.data != null) {
                  final userData = snapshot.data!.data() as Map<String, dynamic>?;
                  if (userData != null) {
                    username = userData['username'] ?? 'مستخدم';
                    profileImageUrl = userData['profileImageUrl'];
                  }
                }
                
                return Row(
                  children: [
                    // User avatar
                    CircleAvatar(
                      backgroundColor: primaryColor,
                      radius: 20,
                      child: profileImageUrl != null && profileImageUrl.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              profileImageUrl,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Text(
                                username.isNotEmpty ? username[0].toUpperCase() : "U",
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          )
                        : Text(
                            username.isNotEmpty ? username[0].toUpperCase() : "U",
                            style: TextStyle(color: Colors.white),
                          ),
                    ),
                    SizedBox(width: 12),
                    
                    // Username
                    Text(
                      username,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                  ],
                );
              },
            ),
            
            SizedBox(height: 20),
            
            // Post content field
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Text formatting toolbar
                  Row(
                    children: [
                      // Bold button
                      IconButton(
                        icon: Icon(
                          Icons.format_bold,
                          color: _isBold ? primaryColor : Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isBold = !_isBold;
                          });
                        },
                        tooltip: 'خط عريض',
                      ),
                      
                      // Italic button
                      IconButton(
                        icon: Icon(
                          Icons.format_italic,
                          color: _isItalic ? primaryColor : Colors.grey,
                        ),
                        onPressed: () {
                          setState(() {
                            _isItalic = !_isItalic;
                          });
                        },
                        tooltip: 'خط مائل',
                      ),
                      
                      // Multiple Images button
                      IconButton(
                        icon: Icon(
                          Icons.image,
                          color: primaryColor,
                        ),
                        onPressed: _pickImages,
                        tooltip: 'إضافة صور',
                      ),
                      
                      // Multiple files button
                      IconButton(
                        icon: Icon(
                          Icons.attach_file,
                          color: primaryColor,
                        ),
                        onPressed: _pickFiles,
                        tooltip: 'إرفاق ملفات',
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 8),
                  
                  // Content field
                  TextField(
                    controller: _contentController,
                    decoration: InputDecoration(
                      hintText: 'ماذا يدور في ذهنك؟',
                      hintStyle: TextStyle(color: Colors.grey),
                      border: InputBorder.none,
                    ),
                    maxLines: 8,
                    style: TextStyle(
                      fontSize: 16,
                      color: textColor,
                      fontWeight: _isBold ? FontWeight.bold : FontWeight.normal,
                      fontStyle: _isItalic ? FontStyle.italic : FontStyle.normal,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                ],
              ),
            ),
            
            SizedBox(height: 20),
            
            // Selected images preview
            if (_imageFiles.isNotEmpty)
              Column(
               crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الصور المختارة (${_imageFiles.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: textColor,
                    ),
                  ),
                  SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: _imageFiles.length,
                    itemBuilder: (context, index) {
                      return Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              image: DecorationImage(
                                image: FileImage(_imageFiles[index]),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => _removeImage(index),
                              child: Container(
                                padding: EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.5),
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
                ],
              ),
            
            SizedBox(height: 20),
            
            // File attachments preview
            if (_fileAttachments.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الملفات المرفقة (${_fileAttachments.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: textColor,
                    ),
                  ),
                  SizedBox(height: 8),
                  ...List.generate(
                    _fileAttachments.length,
                    (index) {
                      final file = _fileAttachments[index];
                      final fileName = path.basename(file.path);
                      final fileSize = file.lengthSync();
                      
                      return Card(
                        margin: EdgeInsets.only(bottom: 8),
                        color: cardColor,
                        child: ListTile(
                          leading: Icon(
                            FileService.getFileIcon(_getFileType(path.extension(file.path))),
                            color: primaryColor,
                          ),
                          title: Text(
                            fileName,
                            style: TextStyle(color: textColor),
                          ),
                          subtitle: Text(
                            _formatFileSize(fileSize),
                            style: TextStyle(color: textColor.withOpacity(0.7)),
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.clear, color: Colors.red),
                            onPressed: () => _removeFile(index),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
                
            SizedBox(height: 40),
            
            // Information text
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: primaryColor, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'ملاحظات',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'يمكنك إضافة ملفات متعددة للمنشور. الحد الأقصى لحجم الملف هو 10 ميغابايت.',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}