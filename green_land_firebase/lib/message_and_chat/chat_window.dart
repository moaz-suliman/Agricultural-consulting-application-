import 'dart:io';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

class MessageWindow extends StatefulWidget {
  final String chatId;
  final String otherUserId;
  final String username;
  const MessageWindow({
    super.key,
    required this.chatId,
    required this.otherUserId,
    required this.username,
    required userId,
    required String otherUserName,
  });

  @override
  _MessageWindowState createState() => _MessageWindowState();
}

class _MessageWindowState extends State<MessageWindow> with WidgetsBindingObserver {
  final TextEditingController _messageController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _imagePicker = ImagePicker();
  final Dio _dio = Dio(); // For uploading images
  late User _currentUser;
  final ScrollController _scrollController = ScrollController();
  
  // Selected image file
  File? _selectedImageFile;
  // Selected file for attachment
  File? _selectedFile;
  String? _selectedFileName;
  
  // ImgBB API key
  final String _imgbbApiKey = "b2bd3e6640345175405d92f6162ef07c";
  
  // User status variables
  bool _isOtherUserOnline = false;
  Timestamp? _lastActive;
  String? _otherUserProfileUrl;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser!;
    WidgetsBinding.instance.addObserver(this);
    
    // Update current user status to online
    _updateUserStatus(true);
    
    // Update user's active chat status
    _updateUserActiveChatStatus(true);
    
    // Listen for message changes to scroll to bottom
    FirebaseFirestore.instance
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        // Delay to ensure images are loaded
        Future.delayed(const Duration(milliseconds: 300), () {
          _scrollToBottom();
        });
      }
    });
    
    // Load other user's profile image
    _loadOtherUserProfile();
    
    // Listen to other user's status changes
    _listenToUserStatus();
    
    // Mark messages as read when entering chat
    _markMessagesAsRead();
  }

  // Load the other user's profile details
  Future<void> _loadOtherUserProfile() async {
    try {
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(widget.otherUserId)
          .get();
      
      if (userDoc.exists) {
        setState(() {
          final userData = userDoc.data() as Map<String, dynamic>;
          _otherUserProfileUrl = userData['profileImageUrl'];
        });
      }
    } catch (e) {
      print('Error loading other user profile: $e');
    }
  }
  
  // Listen to the other user's online status
  void _listenToUserStatus() {
    _firestore
        .collection('userStatus')
        .doc(widget.otherUserId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final statusData = snapshot.data() as Map<String, dynamic>;
        setState(() {
          _isOtherUserOnline = statusData['isOnline'] ?? false;
          _lastActive = statusData['lastActive'] as Timestamp?;
        });
      }
    });
  }
  
  // Update current user's status
  Future<void> _updateUserStatus(bool isOnline) async {
    try {
      await _firestore.collection('userStatus').doc(_currentUser.uid).set({
        'isOnline': isOnline,
        'lastActive': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating user status: $e');
    }
  }
  
  // Update user's active chat status
  Future<void> _updateUserActiveChatStatus(bool isActive) async {
    try {
      await _firestore.collection('activeChats').doc(_currentUser.uid).set({
        'chatId': widget.chatId,
        'isActive': isActive,
        'timestamp': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      print('Updated active chat status: isActive=$isActive for chat=${widget.chatId}');
    } catch (e) {
      print('Error updating active chat status: $e');
    }
  }
  
  // Check if the other user is viewing this chat
  Future<bool> isOtherUserViewingChat() async {
    try {
      final docSnapshot = await _firestore
          .collection('activeChats')
          .doc(widget.otherUserId)
          .get();
      
      if (!docSnapshot.exists) {
        return false;
      }
      
      final data = docSnapshot.data();
      return data != null && 
             data['chatId'] == widget.chatId && 
             data['isActive'] == true;
    } catch (e) {
      print('Error checking if other user is viewing chat: $e');
      return false;
    }
  }
  
  // Mark messages as read
  Future<void> _markMessagesAsRead() async {
    try {
      // Get unread messages not sent by current user
      final messagesSnapshot = await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .where('senderId', isNotEqualTo: _currentUser.uid)
          .where('isRead', isEqualTo: false)
          .get();
      
      if (messagesSnapshot.docs.isEmpty) return;
      
      // Create batch update
      final batch = _firestore.batch();
      for (final doc in messagesSnapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      
      // Commit batch
      await batch.commit();
      print('Marked ${messagesSnapshot.docs.length} messages as read');
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App in foreground, user is online
      _updateUserStatus(true);
      _updateUserActiveChatStatus(true);
      _markMessagesAsRead();
    } else {
      // App in background, user is offline
      _updateUserStatus(false);
      _updateUserActiveChatStatus(false);
    }
  }

  @override
  void dispose() {
    // Set user status to offline when leaving the chat
    _updateUserStatus(false);
    _updateUserActiveChatStatus(false);
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  // Format the last active time
  String _formatLastActive(Timestamp? timestamp) {
    if (timestamp == null) return 'Last seen: Unknown';
    
    final now = DateTime.now();
    final lastActiveTime = timestamp.toDate();
    final difference = now.difference(lastActiveTime);
    
    if (difference.inSeconds < 60) {
      return 'Last seen just now';
    } else if (difference.inMinutes < 60) {
      return 'Last seen ${difference.inMinutes} min ago';
    } else if (difference.inHours < 24) {
      return 'Last seen ${difference.inHours} hr ago';
    } else if (difference.inDays < 7) {
      return 'Last seen ${difference.inDays} days ago';
    } else {
      return 'Last seen on ${DateFormat('MMM d').format(lastActiveTime)}';
    }
  }

  // Start a video call by generating a Jitsi Meet URL and opening it in browser
  Future<void> _startVideoCall() async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Starting video call...'))
      );
      
      // Create a unique room name using the chat ID and timestamp
      final String roomName = 'chat_${widget.chatId}_${DateTime.now().millisecondsSinceEpoch}';
      
      // Create Jitsi Meet URL with parameters to disable lobby
      // config.disableDeepLinking=true: Prevents redirect to Jitsi app if installed
      // config.prejoinPageEnabled=false: Skips the pre-join page
      // config.startWithVideoMuted=false: Starts with video enabled
      // config.startWithAudioMuted=false: Starts with audio enabled  
      final String jitsiUrl = 'https://meet.jit.si/$roomName#config.prejoinPageEnabled=false&config.startWithVideoMuted=false&config.disablePrejoinDisplayName=true&config.lobby.enabled=false';
      
      print("Generated Jitsi URL: $jitsiUrl");
      
      // Check if other user is active in chat
      final isOtherUserActive = await isOtherUserViewingChat();
      
      // Send the meeting link to the chat
      await FirebaseFirestore.instance.collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'senderId': _currentUser.uid,
        'message': "I started a video call - tap to join",
        'type': 'video_call',
        'jitsiUrl': jitsiUrl,
        'creatorId': _currentUser.uid, // Mark who created the call
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': isOtherUserActive,
      });
      
      // Update the last message in the main chat document
      await FirebaseFirestore.instance.collection('chats')
          .doc(widget.chatId)
          .update({
        'lastMessage': '📹 Video Call',
        'lastTimestamp': FieldValue.serverTimestamp(),
      });
      
      // Send notification if the other user is not active
      if (!isOtherUserActive) {
        _sendVideoCallNotification(jitsiUrl);
      }
      
      // Open the URL in browser - the creator needs to join first
      final Uri uri = Uri.parse(jitsiUrl);
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication, // Opens in external browser
      );
    } catch (e) {
      print("Error starting video call: $e");
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error starting video call: $e')),
      );
    }
  }

  // Send video call notification with URL
  Future<void> _sendVideoCallNotification(String jitsiUrl) async {
    try {
      // Get user info
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser.uid)
          .get();
      
      if (!userDoc.exists) return;
      
      final userData = userDoc.data() as Map<String, dynamic>;
      final senderName = userData['username'] ?? 'User';
      
      // Create notification in Firestore
      await _firestore.collection('notifications').add({
        'title': 'مكالمة فيديو',
        'body': '$senderName يدعوك لمكالمة فيديو',
        'type': 'video_call',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': widget.otherUserId,
        'senderId': _currentUser.uid,
        'senderName': senderName,
        'actionData': widget.chatId,
        'jitsiUrl': jitsiUrl,
      });
      
      print('Video call notification sent to user: ${widget.otherUserId}');
    } catch (e) {
      print('Error sending video call notification: $e');
    }
  }

  // Function to send a text message
  void _sendMessage(String message) async {
    if (message.isEmpty && _selectedImageFile == null && _selectedFile == null) {
      return;
    }
    
    if (message.isNotEmpty) {
      final isOtherUserActive = await isOtherUserViewingChat();
      
      await FirebaseFirestore.instance.collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'senderId': _currentUser.uid,
        'message': message,
        'type': 'text',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': isOtherUserActive, // Mark as read if other user is active
      });
      
      // Update the last message and timestamp in the main chat document
      await FirebaseFirestore.instance.collection('chats')
          .doc(widget.chatId)
          .update({
        'lastMessage': message,
        'lastTimestamp': FieldValue.serverTimestamp(),
      });
      
      // Send notification if the other user is not in the chat
      if (!isOtherUserActive) {
        _sendNotification(message);
      } else {
        print('Other user is active in chat. No notification sent.');
      }
      
      _messageController.clear();
    }
    
    // If there's a selected image, send it
    if (_selectedImageFile != null) {
      await _uploadAndSendImage(_selectedImageFile!);
      setState(() {
        _selectedImageFile = null;
      });
    }
    
    // If there's a selected file, send it
    if (_selectedFile != null) {
      await _uploadAndSendFile(_selectedFile!, _selectedFileName!);
      setState(() {
        _selectedFile = null;
        _selectedFileName = null;
      });
    }
  }
  
  // Send notification to other user
  Future<void> _sendNotification(String message) async {
    try {
      // Get user info
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser.uid)
          .get();
      
      if (!userDoc.exists) return;
      
      final userData = userDoc.data() as Map<String, dynamic>;
      final senderName = userData['username'] ?? 'User';
      
      // Create notification in Firestore
      await _firestore.collection('notifications').add({
        'title': 'رسالة جديدة',
        'body': '$senderName: ${message.length > 50 ? message.substring(0, 47) + "..." : message}',
        'type': 'chat_message',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': widget.otherUserId,
        'senderId': _currentUser.uid,
        'senderName': senderName,
        'actionData': widget.chatId, // The chat ID for navigation
      });
      
      print('Notification sent to user: ${widget.otherUserId}');
    } catch (e) {
      print('Error sending notification: $e');
    }
  }

  // Function to pick an image
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 80,
      );
      
      if (pickedFile != null) {
        setState(() {
          _selectedImageFile = File(pickedFile.path);
        });
        
        // Show a snackbar indicating the image is ready to send
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image selected. Press send to upload.'))
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }
  
  // Function to pick a file
  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();
      
      if (result != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
          _selectedFileName = result.files.single.name;
        });
        
        // Show a snackbar indicating the file is ready to send
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File selected. Press send to upload.'))
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking file: $e')),
      );
    }
  }

  // Function to upload and send image
  Future<void> _uploadAndSendImage(File imageFile) async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uploading image...'))
      );
      
      // Create form data for upload
      String fileName = path.basename(imageFile.path);
      
      // Using Dio
      FormData formData = FormData.fromMap({
        'key': _imgbbApiKey,
        'image': await MultipartFile.fromFile(imageFile.path, filename: fileName),
      });
      
      Response response = await _dio.post(
        'https://api.imgbb.com/1/upload',
        data: formData,
      );
      
      if (response.statusCode == 200) {
        // Get the image URL from the response
        String imageUrl = response.data['data']['url'];
        
        // Check if other user is active in chat
        final isOtherUserActive = await isOtherUserViewingChat();
        
        // Send message with image URL
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .collection('messages')
            .add({
          'senderId': _currentUser.uid,
          'imageUrl': imageUrl,
          'type': 'image',
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': isOtherUserActive, // Mark as read if other user is viewing
        });
        
        // Update the last message and timestamp in the main chat document
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .update({
          'lastMessage': '📷 Photo',
          'lastTimestamp': FieldValue.serverTimestamp(),
        });
        
        // Send notification if the other user is not in the chat
        if (!isOtherUserActive) {
          _sendImageNotification();
        }
        
        // Dismiss loading indicator
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image sent successfully'))
        );
      } else {
        throw Exception('Failed to upload image: ${response.statusCode}');
      }
    } catch (e) {
      // If Dio method fails, try http method as fallback
      try {
        await _uploadToImgBBWithHttp(imageFile);
      } catch (httpError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error uploading image: $httpError')),
        );
      }
    }
  }
  
  // Send image notification
  Future<void> _sendImageNotification() async {
    try {
      // Get user info
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser.uid)
          .get();
      
      if (!userDoc.exists) return;
      
      final userData = userDoc.data() as Map<String, dynamic>;
      final senderName = userData['username'] ?? 'User';
      
      // Create notification in Firestore
      await _firestore.collection('notifications').add({
        'title': 'صورة جديدة',
        'body': '$senderName أرسل صورة',
        'type': 'chat_image',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': widget.otherUserId,
        'senderId': _currentUser.uid,
        'senderName': senderName,
        'actionData': widget.chatId, // The chat ID for navigation
      });
      
      print('Image notification sent to user: ${widget.otherUserId}');
    } catch (e) {
      print('Error sending image notification: $e');
    }
  }

  // Function to upload to ImgBB with HTTP
  Future<void> _uploadToImgBBWithHttp(File imageFile) async {
    try {
      // Convert image to base64
      List<int> imageBytes = await imageFile.readAsBytes();
      String base64Image = base64Encode(imageBytes);
      
      // Create request
      var request = http.MultipartRequest('POST', Uri.parse('https://api.imgbb.com/1/upload'))
        ..fields['key'] = _imgbbApiKey
        ..fields['image'] = base64Image;
      
      var response = await request.send();
      
      if (response.statusCode == 200) {
        // Get response data
        var responseData = await response.stream.bytesToString();
        var jsonData = json.decode(responseData);
        
        // Get the image URL
        String imageUrl = jsonData['data']['url'];
        
        // Check if other user is active in chat
        final isOtherUserActive = await isOtherUserViewingChat();
        
        // Send message with image URL
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .collection('messages')
            .add({
          'senderId': _currentUser.uid,
          'imageUrl': imageUrl,
          'type': 'image',
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': isOtherUserActive,
        });
        
        // Update the last message and timestamp in the main chat document
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .update({
          'lastMessage': '📷 Photo',
          'lastTimestamp': FieldValue.serverTimestamp(),
        });
        
        // Send notification if the other user is not in the chat
        if (!isOtherUserActive) {
          _sendImageNotification();
        }
        
        // Dismiss loading indicator
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image sent successfully'))
        );
      } else {
        throw Exception('Failed to upload image: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading image with HTTP: $e')),
      );
    }
  }
  
  // Function to upload and send file
  Future<void> _uploadAndSendFile(File file, String fileName) async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uploading file...'))
      );
      
      // For simplicity, we'll use the same ImgBB service for files
      // Note: ImgBB is primarily for images, so this works best with PDFs and other supported formats
      
      FormData formData = FormData.fromMap({
        'key': _imgbbApiKey,
        'image': await MultipartFile.fromFile(file.path, filename: fileName),
      });
      
      Response response = await _dio.post(
        'https://api.imgbb.com/1/upload',
        data: formData,
      );
      
      if (response.statusCode == 200) {
        // Get the file URL from the response
        String fileUrl = response.data['data']['url'];
        
        // Check if other user is active in chat
        final isOtherUserActive = await isOtherUserViewingChat();
        
        // Send message with file URL
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .collection('messages')
            .add({
          'senderId': _currentUser.uid,
          'fileUrl': fileUrl,
          'fileName': fileName,
          'type': 'file',
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': isOtherUserActive,
        });
        
        // Update the last message and timestamp in the main chat document
        await FirebaseFirestore.instance.collection('chats')
            .doc(widget.chatId)
            .update({
          'lastMessage': '📎 File: $fileName',
          'lastTimestamp': FieldValue.serverTimestamp(),
        });
        
        // Send notification if the other user is not in the chat
        if (!isOtherUserActive) {
          _sendFileNotification(fileName);
        }
        
        // Dismiss loading indicator
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File sent successfully'))
        );
      } else {
        throw Exception('Failed to upload file: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading file: $e')),
      );
    }
  }
  
  // Send file notification
  Future<void> _sendFileNotification(String fileName) async {
    try {
      // Get user info
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(_currentUser.uid)
          .get();
      
      if (!userDoc.exists) return;
      
      final userData = userDoc.data() as Map<String, dynamic>;
      final senderName = userData['username'] ?? 'User';
      
      // Create notification in Firestore
      await _firestore.collection('notifications').add({
        'title': 'ملف جديد',
        'body': '$senderName أرسل ملف: $fileName',
        'type': 'chat_file',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': widget.otherUserId,
        'senderId': _currentUser.uid,
        'senderName': senderName,
        'actionData': widget.chatId, // The chat ID for navigation
      });
      
      print('File notification sent to user: ${widget.otherUserId}');
    } catch (e) {
      print('Error sending file notification: $e');
    }
  }

  // Function to scroll to the bottom
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // Function to edit a message
  Future<void> _editMessage(String messageId, String currentText) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final inputFillColor = isDarkMode ? Colors.grey[800] : Colors.grey[200];
    
    TextEditingController editController = TextEditingController(text: currentText);
    
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text(
          'Edit Message',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: editController,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            hintText: 'Edit your message',
            hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
            filled: true,
            fillColor: inputFillColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          ),
          autofocus: true,
          maxLines: null,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: primaryColor),
            ),
          ),
          TextButton(
            onPressed: () async {
              if (editController.text.isNotEmpty) {
                await FirebaseFirestore.instance
                    .collection('chats')
                    .doc(widget.chatId)
                    .collection('messages')
                    .doc(messageId)
                    .update({
                  'message': editController.text,
                  'edited': true,
                });
                
                Navigator.pop(context);
              }
            },
            child: Text(
              'Save',
              style: TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Function to delete a message
  Future<void> _deleteMessage(String messageId) async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text(
          'Delete Message',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this message?',
          style: TextStyle(color: textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: primaryColor),
            ),
          ),
          TextButton(
           onPressed: () async {
             await FirebaseFirestore.instance
                 .collection('chats')
                 .doc(widget.chatId)
                 .collection('messages')
                 .doc(messageId)
                 .delete();
             
             Navigator.pop(context);
           },
           child: Text(
             'Delete',
             style: TextStyle(
               color: Colors.red,
               fontWeight: FontWeight.bold,
             ),
           ),
         ),
       ],
     ),
   );
 }

 // Function to show message options
 void _showMessageOptions(String messageId, String messageType, String content) {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
   final textColor = isDarkMode ? Colors.white : Colors.black87;
   
   showModalBottomSheet(
     context: context,
     backgroundColor: backgroundColor,
     shape: RoundedRectangleBorder(
       borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
     ),
     builder: (context) => SafeArea(
       child: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           if (messageType == 'text')
             ListTile(
               leading: Icon(Icons.edit, color: primaryColor),
               title: Text(
                 'Edit Message',
                 style: TextStyle(color: textColor),
               ),
               onTap: () {
                 Navigator.pop(context);
                 _editMessage(messageId, content);
               },
             ),
           ListTile(
             leading: Icon(Icons.delete, color: Colors.red),
             title: Text(
               'Delete Message',
               style: TextStyle(color: Colors.red),
             ),
             onTap: () {
               Navigator.pop(context);
               _deleteMessage(messageId);
             },
           ),
         ],
       ),
     ),
   );
 }

 // Function to build the message list from Firestore
 Widget _buildMessageList() {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   
   return StreamBuilder<QuerySnapshot>(
     stream: FirebaseFirestore.instance.collection('chats')
         .doc(widget.chatId)
         .collection('messages')
         .orderBy('timestamp')
         .snapshots(),
     builder: (context, snapshot) {
       if (!snapshot.hasData) {
         return Center(child: CircularProgressIndicator(color: primaryColor));
       }
       
       var messages = snapshot.data!.docs;
       
       // Schedule scrolling to bottom after the build is complete
       WidgetsBinding.instance.addPostFrameCallback((_) {
         if (messages.isNotEmpty) {
           _scrollToBottom();
         }
       });
       
       // Mark messages as read
       _markMessagesAsReadInUI(messages);
       
       return ListView.builder(
         controller: _scrollController,
         itemCount: messages.length,
         padding: const EdgeInsets.only(bottom: 10),
         itemBuilder: (context, index) {
           var message = messages[index];
           var messageData = message.data() as Map<String, dynamic>;
           bool isSender = messageData['senderId'] == _currentUser.uid;
           String messageType = messageData['type'] ?? 'text';
           String messageId = message.id;
           
           // Get content for message options
           String messageContent = '';
           if (messageType == 'text') {
             messageContent = messageData['message'] ?? '';
           } else if (messageType == 'image') {
             messageContent = messageData['imageUrl'] ?? '';
           } else if (messageType == 'file') {
             messageContent = messageData['fileUrl'] ?? '';
           } else if (messageType == 'video_call') {
             messageContent = messageData['message'] ?? '';
           }
           
           return Align(
             alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
             child: GestureDetector(
               onLongPress: isSender ? () {
                 _showMessageOptions(messageId, messageType, messageContent);
               } : null,
               child: _buildMessageBubble(messageData, messageType, isSender),
             ),
           );
         },
       );
     },
   );
 }
 
 // Mark messages as read in UI (without batch update to Firestore)
 void _markMessagesAsReadInUI(List<QueryDocumentSnapshot> messages) {
   // Update messages that aren't read yet to avoid excessive Firestore writes
   bool needsUpdate = false;
   
   for (final message in messages) {
     final messageData = message.data() as Map<String, dynamic>;
     if (messageData['senderId'] != _currentUser.uid && messageData['isRead'] == false) {
       needsUpdate = true;
       break;
     }
   }
   
   // Only update Firestore if there are unread messages
   if (needsUpdate) {
     Future.delayed(Duration.zero, () => _markMessagesAsRead());
   }
 }

 // Function to build different types of message bubbles
 Widget _buildMessageBubble(Map<String, dynamic> messageData, String type, bool isSender) {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final textColor = isDarkMode ? Colors.white : Colors.black87;
   
   // Determine bubble colors based on sender and theme
   final bubbleColor = isSender 
       ? (isDarkMode ? primaryColor.withOpacity(0.7) : primaryColor.withOpacity(0.2))
       : (isDarkMode ? Colors.grey[800] : Colors.grey[200]);
   
   final textStyle = TextStyle(
     color: isSender 
         ? (isDarkMode ? Colors.white : HSLColor.fromColor(primaryColor).withLightness(0.3).toColor())
         : textColor,
     fontSize: 16,
   );
   
   Widget content;
   
   switch (type) {
     case 'video_call':
       // Get the Jitsi URL from the message
       final String jitsiUrl = messageData['jitsiUrl'] ?? '';
       final String creatorId = messageData['creatorId'] ?? '';
       
       content = InkWell(
         onTap: () async {
           try {
             final Uri uri = Uri.parse(jitsiUrl);
             
             // Show appropriate message based on if user is creator
             if (creatorId == _currentUser.uid) {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(content: Text('Opening your video call...'))
               );
             } else {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(content: Text('Joining video call...'))
               );
             }
             
             await launchUrl(
               uri,
               mode: LaunchMode.externalApplication, // Opens in external browser
             );
           } catch (e) {
             ScaffoldMessenger.of(context).showSnackBar(
               SnackBar(content: Text('Error opening video call: $e')),
             );
           }
         },
         child: Container(
           padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
           decoration: BoxDecoration(
             color: isDarkMode ? Colors.blue.shade800 : Colors.blue.shade600,
             borderRadius: BorderRadius.circular(12),
             boxShadow: [
               BoxShadow(
                 color: Colors.black.withOpacity(0.1),
                 blurRadius: 4,
                 offset: Offset(0, 2),
               ),
             ],
           ),
           child: Row(
             mainAxisSize: MainAxisSize.min,
             children: [
               Icon(
                 Icons.videocam, 
                 color: Colors.white,
                 size: 24,
               ),
               const SizedBox(width: 10),
               Flexible(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       'Video Call',
                       style: TextStyle(
                         fontWeight: FontWeight.bold,
                         color: Colors.white,
                         fontSize: 16,
                       ),
                     ),
                     Text(
                       'Tap to join',
                       style: TextStyle(
                         fontSize: 13,
                         color: Colors.white.withOpacity(0.9),
                       ),
                     ),
                   ],
                 ),
               ),
             ],
           ),
         ),
       );
       break;
       
     case 'image':
       content = ClipRRect(
         borderRadius: BorderRadius.circular(8),
         child: CachedNetworkImage(
           imageUrl: messageData['imageUrl'] ?? '',
           width: 200,
           fit: BoxFit.cover,
           placeholder: (context, url) => SizedBox(
             height: 150,
             width: 200,
             child: Center(
               child: CircularProgressIndicator(
                 color: primaryColor,
               ),
             ),
           ),
           errorWidget: (context, url, error) {
             print('Error loading image: $error, URL: $url');
             return Container(
               width: 200,
               height: 150,
               color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
               child: Center(
                 child: Icon(Icons.error, color: Colors.red),
               ),
             );
           },
         ),
       );
       break;
     
     case 'file':
       final fileCardColor = isDarkMode ? Colors.grey[700] : Colors.grey[100];
       final fileTextColor = isDarkMode ? Colors.white : Colors.black87;
       
       content = GestureDetector(
         onTap: () async {
           final url = messageData['fileUrl'] ?? '';
           if (url.isNotEmpty) {
             try {
               final Uri uri = Uri.parse(url);
               if (await canLaunchUrl(uri)) {
                 await launchUrl(uri);
               } else {
                 ScaffoldMessenger.of(context).showSnackBar(
                   SnackBar(content: Text('Could not open file: $url')),
                 );
               }
             } catch (e) {
               ScaffoldMessenger.of(context).showSnackBar(
                 SnackBar(content: Text('Error opening file: $e')),
               );
             }
           }
         },
         child: Container(
           width: 200,
           padding: const EdgeInsets.all(12),
           decoration: BoxDecoration(
             color: fileCardColor,
             borderRadius: BorderRadius.circular(8),
           ),
           child: Row(
             children: [
               Icon(Icons.insert_drive_file, size: 30, color: primaryColor),
               const SizedBox(width: 8),
               Expanded(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       messageData['fileName'] ?? 'File',
                       style: TextStyle(
                         fontWeight: FontWeight.bold,
                         color: fileTextColor,
                       ),
                       maxLines: 1,
                       overflow: TextOverflow.ellipsis,
                     ),
                     Text(
                       'Tap to open',
                       style: TextStyle(
                         fontSize: 12,
                         color: fileTextColor.withOpacity(0.7),
                       ),
                     ),
                   ],
                 ),
               ),
             ],
           ),
         ),
       );
       break;
     
     case 'text':
     default:
       content = Column(
         crossAxisAlignment: isSender ? CrossAxisAlignment.end : CrossAxisAlignment.start,
         children: [
           Text(
             messageData['message'] ?? '',
             style: textStyle,
           ),
           if (messageData['edited'] == true)
             Text(
               'edited',
               style: TextStyle(
                 fontSize: 10,
                 fontStyle: FontStyle.italic,
                 color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
               ),
             ),
         ],
       );
   }
   
   return Card(
     margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
     color: type == 'video_call' ? Colors.transparent : bubbleColor,
     shape: RoundedRectangleBorder(
       borderRadius: BorderRadius.circular(12),
     ),
     elevation: type == 'video_call' ? 0 : 1,
     child: Padding(
       padding: const EdgeInsets.all(10),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           content,
           if (type != 'video_call') SizedBox(height: 4),
           if (type != 'video_call')
             Row(
               mainAxisSize: MainAxisSize.min,
               children: [
                 Text(
                   _formatTimestamp(messageData['timestamp']),
                   style: TextStyle(
                     fontSize: 10,
                     color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                   ),
                 ),
                 // Add read status indicators for sender's messages
                 if (isSender) ...[
                   SizedBox(width: 4),
                   Icon(
                     messageData['isRead'] == true ? Icons.done_all : Icons.done,
                     size: 12,
                     color: messageData['isRead'] == true
                         ? Colors.blue
                         : (isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                   ),
                 ],
               ],
             ),
         ],
       ),
     ),
   );
 }
 
 // Format timestamp for messages
 String _formatTimestamp(dynamic timestamp) {
   if (timestamp == null) return '';
   
   final DateTime dateTime = timestamp is Timestamp
       ? timestamp.toDate()
       : DateTime.now();
   
   final now = DateTime.now();
   final today = DateTime(now.year, now.month, now.day);
   final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
   
   if (messageDate == today) {
     // Today - show time only
     return DateFormat('h:mm a').format(dateTime);
   } else if (messageDate == today.subtract(Duration(days: 1))) {
     // Yesterday
     return 'Yesterday, ${DateFormat('h:mm a').format(dateTime)}';
   } else {
     // Another day
     return DateFormat('MMM d, h:mm a').format(dateTime);
   }
 }

 // Function to show image source options
 void _showImageSourceOptions() {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
   final textColor = isDarkMode ? Colors.white : Colors.black87;
   
   showModalBottomSheet(
     context: context,
     backgroundColor: backgroundColor,
     shape: RoundedRectangleBorder(
       borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
     ),
     builder: (context) => SafeArea(
       child: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           ListTile(
             leading: Icon(Icons.photo_camera, color: primaryColor),
             title: Text(
               'Take a photo',
               style: TextStyle(color: textColor),
             ),
             onTap: () {
               Navigator.pop(context);
               _pickImage(ImageSource.camera);
             },
           ),
           ListTile(
             leading: Icon(Icons.photo_library, color: primaryColor),
             title: Text(
               'Choose from gallery',
               style: TextStyle(color: textColor),
             ),
             onTap: () {
               Navigator.pop(context);
               _pickImage(ImageSource.gallery);
             },
           ),
           ListTile(
             leading: Icon(Icons.attach_file, color: primaryColor),
             title: Text(
               'Attach file',
               style: TextStyle(color: textColor),
             ),
             onTap: () {
               Navigator.pop(context);
               _pickFile();
             },
           ),
         ],
       ),
     ),
   );
 }

// Preview widget for selected media
 Widget _buildMediaPreview() {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final previewBgColor = isDarkMode ? Colors.grey[800] : Colors.grey[200];
   final textColor = isDarkMode ? Colors.white : Colors.black87;
   
   if (_selectedImageFile != null) {
     return Container(
       height: 100,
       width: double.infinity,
       margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
       decoration: BoxDecoration(
         color: previewBgColor,
         borderRadius: BorderRadius.circular(12),
         border: Border.all(
           color: isDarkMode 
               ? primaryColor.withOpacity(0.3) 
               : HSLColor.fromColor(primaryColor).withLightness(0.8).toColor(),
         ),
       ),
       child: Row(
         children: [
           ClipRRect(
             borderRadius: const BorderRadius.only(
               topLeft: Radius.circular(12),
               bottomLeft: Radius.circular(12),
             ),
             child: Image.file(
               _selectedImageFile!,
               height: 100,
               width: 100,
               fit: BoxFit.cover,
             ),
           ),
           const SizedBox(width: 10),
           Expanded(
             child: Text(
               'Image selected. Press send to upload.',
               style: TextStyle(color: textColor),
             ),
           ),
           IconButton(
             icon: Icon(Icons.close, color: primaryColor),
             onPressed: () {
               setState(() {
                 _selectedImageFile = null;
               });
             },
           ),
         ],
       ),
     );
   } else if (_selectedFile != null) {
     return Container(
       height: 80,
       width: double.infinity,
       margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
       decoration: BoxDecoration(
         color: previewBgColor,
         borderRadius: BorderRadius.circular(12),
         border: Border.all(
           color: isDarkMode 
               ? primaryColor.withOpacity(0.3) 
               : HSLColor.fromColor(primaryColor).withLightness(0.8).toColor(),
         ),
       ),
       child: Row(
         children: [
           Container(
             height: 80,
             width: 80,
             decoration: BoxDecoration(
               color: isDarkMode 
                   ? primaryColor.withOpacity(0.2) 
                   : HSLColor.fromColor(primaryColor).withLightness(0.9).toColor(),
               borderRadius: const BorderRadius.only(
                 topLeft: Radius.circular(12),
                 bottomLeft: Radius.circular(12),
               ),
             ),
             child: Center(
               child: Icon(Icons.insert_drive_file, size: 40, color: primaryColor),
             ),
           ),
           const SizedBox(width: 10),
           Expanded(
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               mainAxisAlignment: MainAxisAlignment.center,
               children: [
                 Text(
                   _selectedFileName ?? 'File',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     color: textColor,
                   ),
                   maxLines: 1,
                   overflow: TextOverflow.ellipsis,
                 ),
                 Text(
                   'Press send to upload',
                   style: TextStyle(
                     color: textColor.withOpacity(0.7),
                     fontSize: 12,
                   ),
                 ),
               ],
             ),
           ),
           IconButton(
             icon: Icon(Icons.close, color: primaryColor),
             onPressed: () {
               setState(() {
                 _selectedFile = null;
                 _selectedFileName = null;
               });
             },
           ),
         ],
       ),
     );
   } else {
     return const SizedBox.shrink();
   }
 }

 @override
 Widget build(BuildContext context) {
   final isDarkMode = Theme.of(context).brightness == Brightness.dark;
   final primaryColor = Theme.of(context).primaryColor;
   final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
   final textColor = isDarkMode ? Colors.white : Colors.black87;
   final inputFillColor = isDarkMode ? Colors.grey[800] : Colors.grey[200];
   
   return Scaffold(
     backgroundColor: backgroundColor,
     appBar: AppBar(
       backgroundColor: primaryColor,
       elevation: 0,
       title: Row(
         children: [
           // Profile picture
           StreamBuilder<DocumentSnapshot>(
             stream: FirebaseFirestore.instance
                 .collection('users')
                 .doc(widget.otherUserId)
                 .snapshots(),
             builder: (context, snapshot) {
               String? profileImageUrl;
               
               if (snapshot.hasData && snapshot.data != null) {
                 final userData = snapshot.data!.data() as Map<String, dynamic>?;
                 if (userData != null) {
                   profileImageUrl = userData['profileImageUrl'];
                 }
               }
               
               return Stack(
                 children: [
                   Container(
                     width: 40,
                     height: 40,
                     decoration: BoxDecoration(
                       shape: BoxShape.circle,
                       border: Border.all(
                         color: Colors.white,
                         width: 2,
                       ),
                     ),
                     child: ClipOval(
                       child: profileImageUrl != null && profileImageUrl.isNotEmpty
                           ? CachedNetworkImage(
                               imageUrl: profileImageUrl,
                               fit: BoxFit.cover,
                               placeholder: (context, url) => CircularProgressIndicator(
                                 color: Colors.white,
                                 strokeWidth: 2,
                               ),
                               errorWidget: (context, url, error) => Icon(
                                 Icons.person,
                                 color: Colors.white,
                               ),
                             )
                           : Icon(
                               Icons.person,
                               color: Colors.white,
                             ),
                     ),
                   ),
                   
                   // Online status indicator
                   Positioned(
                     right: 0,
                     bottom: 0,
                     child: Container(
                       width: 12,
                       height: 12,
                       decoration: BoxDecoration(
                         color: _isOtherUserOnline ? Colors.green : Colors.grey,
                         shape: BoxShape.circle,
                         border: Border.all(
                           color: Colors.white,
                           width: 2,
                         ),
                       ),
                     ),
                   ),
                 ],
               );
             },
           ),
           
           SizedBox(width: 12),
           
           // User name and status
           Expanded(
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Text(
                   widget.username,
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     color: Colors.white,
                     fontSize: 16,
                   ),
                   overflow: TextOverflow.ellipsis,
                 ),
                 Text(
                   _isOtherUserOnline 
                       ? 'Active now'
                       : _formatLastActive(_lastActive),
                   style: TextStyle(
                     color: Colors.white70,
                     fontSize: 12,
                   ),
                   overflow: TextOverflow.ellipsis,
                 ),
               ],
             ),
           ),
         ],
       ),
       actions: [
         IconButton(
           icon: Icon(Icons.phone, color: Colors.white),
           onPressed: () {
             // Handle voice call (placeholder)
             ScaffoldMessenger.of(context).showSnackBar(
               SnackBar(content: Text('Voice call not implemented yet')),
             );
           },
         ),
         IconButton(
           icon: Icon(Icons.videocam, color: Colors.white),
           onPressed: _startVideoCall, // Use our new video call method
         ),
       ],
     ),
     body: Column(
       children: [
         Expanded(child: _buildMessageList()),
         
         // Preview of selected media
         _buildMediaPreview(),
         
         Padding(
           padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
           child: Row(
             children: [
               // Add attachment button
               IconButton(
                 icon: Icon(Icons.attach_file, color: primaryColor),
                 onPressed: _showImageSourceOptions,
               ),
               Expanded(
                 child: Padding(
                   padding: const EdgeInsets.symmetric(horizontal: 8.0),
                   child: TextField(
                     controller: _messageController,
                     style: TextStyle(color: textColor),
                     decoration: InputDecoration(
                       hintText: 'Type a message...',
                       hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
                       filled: true,
                       fillColor: inputFillColor,
                       contentPadding: const EdgeInsets.symmetric(
                         vertical: 15,
                         horizontal: 20,
                       ),
                       border: OutlineInputBorder(
                         borderRadius: BorderRadius.circular(30),
                         borderSide: BorderSide.none,
                       ),
                       enabledBorder: OutlineInputBorder(
                         borderRadius: BorderRadius.circular(30),
                         borderSide: BorderSide(
                           color: isDarkMode 
                               ? primaryColor.withOpacity(0.3) 
                               : HSLColor.fromColor(primaryColor).withLightness(0.8).toColor(),
                           width: 1.0,
                         ),
                       ),
                       focusedBorder: OutlineInputBorder(
                         borderRadius: BorderRadius.circular(30),
                         borderSide: BorderSide(color: primaryColor, width: 2.0),
                       ),
                     ),
                     onSubmitted: (text) {
                       _sendMessage(text);
                     },
                   ),
                 ),
               ),
               Padding(
                 padding: const EdgeInsets.only(left: 8.0),
                 child: Container(
                   decoration: BoxDecoration(
                     color: primaryColor,
                     shape: BoxShape.circle,
                     boxShadow: [
                       BoxShadow(
                         color: primaryColor.withOpacity(0.4),
                         spreadRadius: 1,
                         blurRadius: 4,
                         offset: Offset(0, 2),
                       ),
                     ],
                   ),
                   child: IconButton(
                     icon: Icon(Icons.send, color: Colors.white),
                     onPressed: () => _sendMessage(_messageController.text),
                   ),
                 ),
               ),
             ],
           ),
         ),
       ],
     ),
   );
 }
}