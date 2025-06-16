import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/image_service.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

class ConsultationChatScreen extends StatefulWidget {
  final String consultationId;
  final bool viewMode;

  const ConsultationChatScreen({
    Key? key,
    required this.consultationId,
    this.viewMode = false,
  }) : super(key: key);

  @override
  State<ConsultationChatScreen> createState() => _ConsultationChatScreenState();
}

class _ConsultationChatScreenState extends State<ConsultationChatScreen> with WidgetsBindingObserver {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  
  // Loading and error states
  bool _isLoading = true;
  bool _isError = false;
  String _errorMessage = '';
  
  // User & consultation data
  String _userRole = '';
  ConsultationModel? _consultation;
  String _currentUserId = '';
  String _currentUserName = '';
  String _otherUserId = '';
  String _otherUserName = '';
  String? _otherUserProfileUrl;
  String? _otherUserType; // To store engineer or farmer type
  
  // UI states
  bool _isSendingMessage = false;
  bool _isEndingConsultation = false;
  bool _isOtherUserOnline = false;
  Timestamp? _lastActive;
  
  // Consultation status listener
  StreamSubscription<DocumentSnapshot>? _consultationStatusSubscription;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
    
    // Update active status
    if (!widget.viewMode) {
      _updateActiveStatus(true);
    }
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!widget.viewMode) {
      _updateActiveStatus(false);
    }
    _scrollController.dispose();
    _messageController.dispose();
    _consultationStatusSubscription?.cancel();
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.viewMode) {
      if (state == AppLifecycleState.resumed) {
        _updateActiveStatus(true);
        _markMessagesAsRead();
      } else if (state == AppLifecycleState.paused) {
        _updateActiveStatus(false);
      }
    }
  }
  
  // Update user's active status in this consultation
  Future<void> _updateActiveStatus(bool isActive) async {
    try {
      await _firestore.collection('activeConsultations').doc(_currentUserId).set({
        'consultationId': widget.consultationId,
        'isActive': isActive,
        'timestamp': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating active status: $e');
    }
  }
  
  // Check if the other user is viewing this consultation
  Future<bool> _isOtherUserViewingConsultation() async {
    try {
      final doc = await _firestore
          .collection('activeConsultations')
          .doc(_otherUserId)
          .get();
          
      if (!doc.exists) return false;
      
      final data = doc.data();
      return data != null && 
             data['consultationId'] == widget.consultationId && 
             data['isActive'] == true;
    } catch (e) {
      print('Error checking other user status: $e');
      return false;
    }
  }
  
  Future<void> _loadData() async {
    try {
      setState(() {
        _isLoading = true;
        _isError = false;
      });
      
      // Get current user info
      _currentUserId = _auth.currentUser!.uid;
      
      // Get user role
      final userDoc = await _firestore
          .collection('users')
          .doc(_currentUserId)
          .get();
          
      if (userDoc.exists) {
        final userData = userDoc.data()!;
        _userRole = userData['userType'] ?? '';
        _currentUserName = userData['username'] ?? '';
        
        // Convert Arabic role to English if needed
        if (_userRole == 'مزارع') {
          _userRole = 'farmer';
        } else if (_userRole == 'مهندس زراعي') {
          _userRole = 'agricultural_engineer';
        }
      }
      
      // Get consultation data
      final consultationDoc = await _firestore
          .collection('consultations')
          .doc(widget.consultationId)
          .get();
          
      if (!consultationDoc.exists) {
        throw 'Consultation not found';
      }
      
      _consultation = ConsultationModel.fromJson(consultationDoc.data()!);
      
      // If consultation is already completed, show view mode
      if (_consultation!.status == ConsultationModel.STATUS_COMPLETED && !widget.viewMode) {
        // Show a snackbar to inform the user
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إنهاء هذه الاستشارة')),
          );
          
          // Navigate back to previous screen
          Future.delayed(Duration(seconds: 2), () {
            Navigator.pop(context);
          });
        });
      }
      
      // Determine the other user
      if (_userRole == 'farmer') {
        _otherUserId = _consultation!.engineerId;
        _otherUserName = _consultation!.engineerName;
      } else {
        _otherUserId = _consultation!.farmerId;
        _otherUserName = _consultation!.farmerName;
      }
      
      // Ensure consultation chat document exists
      await _firestore.collection('consultation_chats')
          .doc(widget.consultationId)
          .set({
            'consultationId': widget.consultationId,
            'lastUpdated': FieldValue.serverTimestamp(),
            'participants': [_currentUserId, _otherUserId],
          }, SetOptions(merge: true));
          
      // Get other user's profile info
      await _loadOtherUserProfile();
      
      // Listen to the other user's online status
      _listenToOtherUserStatus();
      
      // Mark messages as read
      _markMessagesAsRead();
      
      // Listen to consultation status changes
      _listenToConsultationStatus();
      
      setState(() {
        _isLoading = false;
      });
      
      // Scroll to bottom after messages load
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isError = true;
        _errorMessage = e.toString();
      });
    }
  }
  
  // Listen to consultation status changes
  void _listenToConsultationStatus() {
    if (widget.viewMode) return; // Don't listen in view mode
    
    _consultationStatusSubscription = _firestore
        .collection('consultations')
        .doc(widget.consultationId)
        .snapshots()
        .listen((snapshot) {
          if (!snapshot.exists) return;
          
          final consultationData = snapshot.data()!;
          final status = consultationData['status'];
          
          // If the consultation status changed to COMPLETED
          if (status == ConsultationModel.STATUS_COMPLETED && 
              _consultation?.status != ConsultationModel.STATUS_COMPLETED) {
            
            setState(() {
              _consultation = ConsultationModel.fromJson(consultationData);
            });
            
            // Show a dialog to inform the user
            _showConsultationEndedDialog();
          }
        });
  }
  
  // Show a dialog when the consultation is ended
  void _showConsultationEndedDialog() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text(
          'تم إنهاء الاستشارة',
          style: TextStyle(color: textColor),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 48,
            ),
            SizedBox(height: 16),
            Text(
              _userRole == 'farmer'
                  ? 'قام المهندس بإنهاء هذه الاستشارة. شكراً لاستخدامك خدمتنا.'
                  : 'لقد قمت بإنهاء هذه الاستشارة بنجاح.',
              style: TextStyle(color: textColor),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Return to previous screen
            },
            child: Text('حسناً'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
            ),
          ),
        ],
      ),
    );
  }
  
  // Load other user's profile data
  Future<void> _loadOtherUserProfile() async {
    try {
      final userDoc = await _firestore
          .collection('users')
          .doc(_otherUserId)
          .get();
          
      if (userDoc.exists) {
        final userData = userDoc.data()!;
        setState(() {
          _otherUserProfileUrl = userData['profileImageUrl'];
          _otherUserType = userData['userType'] ?? '';
          
          // For display purposes, ensure type is in the correct format
          if (_otherUserType == 'agricultural_engineer') {
            _otherUserType = 'مهندس زراعي';
          } else if (_otherUserType == 'farmer') {
            _otherUserType = 'مزارع';
          }
        });
      }
    } catch (e) {
      print('Error loading other user profile: $e');
    }
  }
  
  // Listen to other user's online status
  void _listenToOtherUserStatus() {
    _firestore
        .collection('userStatus')
        .doc(_otherUserId)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists) {
            final data = snapshot.data()!;
            setState(() {
              _isOtherUserOnline = data['isOnline'] ?? false;
              _lastActive = data['lastActive'] as Timestamp?;
            });
          }
        });
  }
  
  // Format last active time
  String _formatLastActive(Timestamp? timestamp) {
    if (timestamp == null) return 'آخر ظهور: غير معروف';
    
    final now = DateTime.now();
    final lastActiveTime = timestamp.toDate();
    final difference = now.difference(lastActiveTime);
    
    if (difference.inSeconds < 60) {
      return 'آخر ظهور: الآن';
    } else if (difference.inMinutes < 60) {
      return 'آخر ظهور: منذ ${difference.inMinutes} دقيقة';
    } else if (difference.inHours < 24) {
      return 'آخر ظهور: منذ ${difference.inHours} ساعة';
    } else if (difference.inDays < 7) {
      return 'آخر ظهور: منذ ${difference.inDays} يوم';
    } else {
      return 'آخر ظهور: ${DateFormat('MMM d', 'ar').format(lastActiveTime)}';
    }
  }
  
  // Mark all unread messages as read
  Future<void> _markMessagesAsRead() async {
    try {
      final batch = _firestore.batch();
      bool hasChanges = false;
      
      final messagesSnapshot = await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .collection('consultation_messages')
          .where('senderId', isNotEqualTo: _currentUserId)
          .where('isRead', isEqualTo: false)
          .get();
          
      for (final doc in messagesSnapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
        hasChanges = true;
      }
      
      if (hasChanges) {
        await batch.commit();
        print('Marked ${messagesSnapshot.docs.length} messages as read');
      }
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }
  
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }
  
  // Send a text message
  Future<void> _sendTextMessage(String text) async {
    if (text.trim().isEmpty) return;
    
    setState(() {
      _isSendingMessage = true;
    });
    
    try {
      // Check if other user is active in this consultation
      final isOtherUserActive = await _isOtherUserViewingConsultation();
      
      // Add message to Firestore
      await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .collection('consultation_messages')
          .add({
            'senderId': _currentUserId,
            'senderName': _currentUserName,
            'content': text,
            'contentType': 'text',
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': isOtherUserActive,
          });
      
      // Update the main consultation_chats document
      await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .update({
            'lastMessage': text,
            'lastSenderId': _currentUserId,
            'lastUpdated': FieldValue.serverTimestamp(),
          });
      
      // Send notification if other user is not active
      if (!isOtherUserActive) {
        await _sendNotification('text', text);
      }
      
      // Clear the input field
      _messageController.clear();
      
      setState(() {
        _isSendingMessage = false;
      });
      
      // Scroll to bottom after sending
      Future.delayed(Duration(milliseconds: 300), () {
        _scrollToBottom();
      });
    } catch (e) {
      setState(() {
        _isSendingMessage = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sending message: $e')),
      );
    }
  }
  
  // Send an image message
  Future<void> _sendImageMessage(File imageFile) async {
    setState(() {
      _isSendingMessage = true;
    });
    
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('جارٍ رفع الصورة...')),
      );
      
      // Upload image to server
      final imageUrl = await ImageService.uploadImageToImgBB(imageFile);
      
      if (imageUrl == null) {
        throw 'Failed to upload image';
      }
      
      // Check if other user is active in this consultation
      final isOtherUserActive = await _isOtherUserViewingConsultation();
      
      // Add message to Firestore
      await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .collection('consultation_messages')
          .add({
            'senderId': _currentUserId,
            'senderName': _currentUserName,
            'content': imageUrl,
            'contentType': 'image',
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': isOtherUserActive,
          });
      
      // Update the main consultation_chats document
      await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .update({
            'lastMessage': '📷 صورة',
            'lastSenderId': _currentUserId,
            'lastUpdated': FieldValue.serverTimestamp(),
          });
      
      // Send notification if other user is not active
      if (!isOtherUserActive) {
        await _sendNotification('image', '');
      }
      
      // Hide loading indicator
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إرسال الصورة بنجاح')),
      );
      
      setState(() {
        _isSendingMessage = false;
      });
      
      // Scroll to bottom after sending
      Future.delayed(Duration(milliseconds: 300), () {
        _scrollToBottom();
      });
    } catch (e) {
      setState(() {
        _isSendingMessage = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sending image: $e')),
      );
    }
  }
  
  // Send notification
  Future<void> _sendNotification(String type, String content) async {
    try {
      String title = '';
      String body = '';
      
      if (type == 'text') {
        title = 'رسالة جديدة';
        
        // Truncate message preview if needed
        if (content.length > 50) {
          body = '$_currentUserName: ${content.substring(0, 47)}...';
        } else {
          body = '$_currentUserName: $content';
        }
      } else if (type == 'image') {
        title = 'صورة جديدة';
        body = '$_currentUserName أرسل صورة';
      }
      
      // Add notification to Firestore
      await _firestore.collection('notifications').add({
        'title': title,
        'body': body,
        'type': 'consultation_message',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': _otherUserId,
        'senderId': _currentUserId,
        'senderName': _currentUserName,
        'actionData': widget.consultationId, // For navigation
        'postId': widget.consultationId, // For backward compatibility
      });
      
    } catch (e) {
      print('Error sending notification: $e');
    }
  }
  
  // End consultation (for agricultural engineers)
  Future<void> _endConsultation() async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Text(
          'تأكيد إنهاء الاستشارة',
          style: TextStyle(color: textColor),
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في إنهاء هذه الاستشارة؟ لن يمكن التراجع عن هذا الإجراء.',
          style: TextStyle(color: textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
            ),
            child: Text('إنهاء الاستشارة'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    setState(() {
      _isEndingConsultation = true;
    });
    
    try {
      // Update consultation status
      await _firestore
          .collection('consultations')
          .doc(widget.consultationId)
          .update({
            'status': ConsultationModel.STATUS_COMPLETED,
            'updatedAt': FieldValue.serverTimestamp(),
          });
      
      // Add a system message showing that the consultation has ended
      await _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .collection('consultation_messages')
          .add({
            'senderId': 'system',
            'senderName': 'النظام',
            'content': 'تم إنهاء الاستشارة بواسطة المهندس',
            'contentType': 'system',
            'timestamp': FieldValue.serverTimestamp(),
            'isRead': true,
          });
      
      // Send notification to the farmer
      await _firestore.collection('notifications').add({
        'title': 'تم إنهاء الاستشارة',
        'body': 'قام المهندس $_currentUserName بإنهاء الاستشارة: ${_consultation?.title ?? ""}',
        'type': 'consultation_completed',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'recipientId': _consultation?.farmerId,
        'senderId': _currentUserId,
        'senderName': _currentUserName,
        'actionData': widget.consultationId,
        'postId': widget.consultationId,
      });
      
      // Show consultation ended dialog which will navigate back after closing
      _showConsultationEndedDialog();
      
    } catch (e) {
      setState(() {
        _isEndingConsultation = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء إنهاء الاستشارة: $e')),
      );
    }
  }
  
  // Initiate a phone call
  Future<void> _initiatePhoneCall() async {
    try {
      final userDoc = await _firestore
          .collection('users')
          .doc(_otherUserId)
          .get();
          
      if (!userDoc.exists) {
        throw 'User not found';
      }
      
      final userData = userDoc.data()!;
      final phoneNumber = userData['phoneNumber'];
      
      if (phoneNumber == null || phoneNumber.toString().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لا يوجد رقم هاتف متاح')),
        );
        return;
      }
      
      // Launch phone call
      final Uri callUri = Uri(scheme: 'tel', path: phoneNumber);
      if (await canLaunchUrl(callUri)) {
        await launchUrl(callUri);
      } else {
        throw 'Could not launch call';
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل بدء المكالمة: $e')),
      );
    }
  }
  
  // Message list builder
  Widget _buildMessageList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('consultation_chats')
          .doc(widget.consultationId)
          .collection('consultation_messages')
          .orderBy('timestamp', descending: false) // Oldest messages first
          .snapshots(),
      builder: (context, snapshot) {
        // Inside the _buildMessageList() method
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: PlantLoadingIndicator());
          }
        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading messages: ${snapshot.error}'),
          );
        }
        
        final messages = snapshot.data?.docs ?? [];
        
        if (messages.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  size: 64,
                  color: Colors.grey[400],
                ),
                SizedBox(height: 16),
                Text(
                  widget.viewMode 
                      ? 'لا توجد رسائل في هذه المحادثة'
                      : 'أرسل أول رسالة للبدء',
                  style: TextStyle(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          );
        }
        
        // Mark messages as read (avoid excessive Firestore writes)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          bool hasUnread = false;
          for (var doc in messages) {
            final data = doc.data() as Map<String, dynamic>;
            if (data['senderId'] != _currentUserId && data['isRead'] == false) {
              hasUnread = true;
              break;
            }
          }
          
          if (hasUnread) {
            _markMessagesAsRead();
          }
          
          // Scroll to bottom on new messages
          if (messages.isNotEmpty) {
            _scrollToBottom();
          }
        });
        
        return ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final messageDoc = messages[index];
            final messageData = messageDoc.data() as Map<String, dynamic>;
            
            final senderId = messageData['senderId'] ?? '';
            final contentType = messageData['contentType'] ?? 'text';
            
            // Check if it's a system message
            if (contentType == 'system') {
              return _buildSystemMessage(messageData);
            }
            
            final isSender = senderId == _currentUserId;
            
            return _buildMessageItem(
              messageData,
              isSender,
              contentType,
            );
          },
        );
      },
    );
  }
  
  // System message (like "Consultation ended")
  Widget _buildSystemMessage(Map<String, dynamic> messageData) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Divider(color: Colors.grey[400]),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              messageData['content'] ?? '',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          Expanded(
            child: Divider(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
  
  // Build individual message bubble
  Widget _buildMessageItem(Map<String, dynamic> messageData, bool isSender, String contentType) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    // Bubble colors
    final bubbleColor = isSender
        ? (isDarkMode ? primaryColor.withOpacity(0.7) : primaryColor.withOpacity(0.2))
        : (isDarkMode ? Colors.grey[800] : Colors.grey[200]);
    
    // Text colors
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    Widget messageContent;
    
    // Build different content based on message type
    if (contentType == 'image') {
      messageContent = GestureDetector(
        onTap: () {
          // Show image in full screen (optional)
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            messageData['content'] ?? '',
            width: 200,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loading) {
              if (loading == null) return child;
              return Container(
                width: 200,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: CircularProgressIndicator(
                    value: loading.expectedTotalBytes != null
                        ? loading.cumulativeBytesLoaded / loading.expectedTotalBytes!
                        : null,
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Container(
                width: 200,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Icon(Icons.error, color: Colors.red),
                ),
              );
            },
          ),
        ),
      );
    } else {
      // Text message
      messageContent = Text(
        messageData['content'] ?? '',
        style: TextStyle(
          color: isSender
              ? (isDarkMode ? Colors.white : Colors.black87)
              : textColor,
          fontSize: 16,
        ),
      );
    }
    
    return Align(
      alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sender name (only for received messages)
            if (!isSender)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  messageData['senderName'] ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ),
            
            // Message content
            messageContent,
            
            // Timestamp and read status
            SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Timestamp
                Text(
                  _formatTimestamp(messageData['timestamp']),
                  style: TextStyle(
                    fontSize: 10,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                
                // Read status for sent messages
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
  
  // Format timestamp for display
  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return '';
    
    final DateTime dateTime = timestamp is Timestamp
        ? timestamp.toDate()
        : DateTime.now();
        
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
    
    if (messageDate == today) {
      // Today, show only time
      return DateFormat('h:mm a').format(dateTime);
    } else if (messageDate == today.subtract(Duration(days: 1))) {
      // Yesterday
      return 'الأمس ${DateFormat('h:mm a').format(dateTime)}';
    } else {
      // Other days
      return DateFormat('MMM d, h:mm a').format(dateTime);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: Row(
          children: [
            // Profile image
            Stack(
              children: [
                CircleAvatar(
                  backgroundColor: primaryColor.withOpacity(0.5),
                  radius: 18,
                  child: _otherUserProfileUrl != null && _otherUserProfileUrl!.isNotEmpty
                    ? ClipOval(
                        child: Image.network(
                          _otherUserProfileUrl!,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            (_userRole == 'farmer') ? Icons.agriculture : Icons.person,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : Icon(
                        (_userRole == 'farmer') ? Icons.agriculture : Icons.person,
                        color: Colors.white,
                      ),
                ),
                
                // Online status indicator
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _isOtherUserOnline ? Colors.green : Colors.grey,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: primaryColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            
            SizedBox(width: 12),
            
            // User name and status
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _otherUserName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      // Show user type (engineer or farmer)
                      Text(
                        _otherUserType ?? (_userRole == 'farmer' ? 'مهندس زراعي' : 'مزارع'),
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      // Show online status
                      Text(
                        _isOtherUserOnline ? 'متصل الآن' : 'غير متصل',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Audio call button
          if (!widget.viewMode && _consultation?.status == ConsultationModel.STATUS_IN_PROGRESS)
            IconButton(
              icon: Icon(Icons.phone, color: Colors.white),
              onPressed: _initiatePhoneCall,
              tooltip: 'اتصال',
            ),
        ],
      ),
      body: _isLoading 
          ? Center(child: PlantLoadingIndicator())
          : _isError
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 48, color: Colors.red),
                      SizedBox(height: 16),
                      Text(
                        'حدث خطأ: $_errorMessage',
                        style: TextStyle(color: textColor),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadData,
                        child: Text('إعادة المحاولة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // Messages
                    Expanded(
                      child: _buildMessageList(),
                    ),
                    
                    // Show a banner if consultation is completed
                    if (_consultation?.status == ConsultationModel.STATUS_COMPLETED)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                        color: Colors.green.withOpacity(0.1),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.green),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'تم إنهاء هذه الاستشارة',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Input area (only for active consultations)
                    if (!widget.viewMode && 
                        _consultation != null && 
                        _consultation!.status == ConsultationModel.STATUS_IN_PROGRESS)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDarkMode ? Colors.grey[850] : Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 3,
                              offset: Offset(0, -1),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Image attachment button
                            IconButton(
                              icon: Icon(Icons.photo, color: primaryColor),
                              onPressed: () async {
                                try {
                                  final ImagePicker picker = ImagePicker();
                                  final XFile? image = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    imageQuality: 80,
                                  );
                                  
                                  if (image != null) {
                                    _sendImageMessage(File(image.path));
                                  }
                                } catch (e) {
                                  print('Error picking image: $e');
                                }
                              },
                            ),
                            
                            // Camera button
                            IconButton(
                              icon: Icon(Icons.camera_alt, color: primaryColor),
                              onPressed: () async {
                                try {
                                  final ImagePicker picker = ImagePicker();
                                  final XFile? photo = await picker.pickImage(
                                    source: ImageSource.camera,
                                    imageQuality: 80,
                                  );
                                  
                                  if (photo != null) {
                                    _sendImageMessage(File(photo.path));
                                  }
                                } catch (e) {
                                  print('Error taking photo: $e');
                                }
                              },
                            ),
                            
                            // Text input field
                            Expanded(
                              child: TextField(
                                controller: _messageController,
                                decoration: InputDecoration(
                                  hintText: 'اكتب رسالتك هنا...',
                                  hintStyle: TextStyle(
                                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                                  ),
                                  filled: true,
                                  fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    borderSide: BorderSide(
                                      color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                                      width: 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                    borderSide: BorderSide(
                                      color: primaryColor,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                
                                onSubmitted: (value) {
                                  if (value.trim().isNotEmpty) {
                                    _sendTextMessage(value);
                                  }
                                },
                              ),
                            ),
                            
                            // Send button
                            Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryColor.withOpacity(0.3),
                                      spreadRadius: 1,
                                      blurRadius: 3,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: IconButton(
                                  icon: Icon(Icons.send, color: Colors.white),
                                  onPressed: _isSendingMessage
                                      ? null
                                      : () {
                                          final text = _messageController.text;
                                          if (text.trim().isNotEmpty) {
                                            _sendTextMessage(text);
                                          }
                                        },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // View mode back button
                    if (widget.viewMode)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDarkMode ? Colors.grey[850] : Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 3,
                              offset: Offset(0, -1),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(Icons.arrow_back),
                          label: Text('العودة'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            padding: EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                  ],
                ),
      // Bottom app bar for engineers to end the consultation
      bottomNavigationBar: (!widget.viewMode && 
                          _userRole == 'agricultural_engineer' && 
                          _consultation != null &&
                          _consultation!.status == ConsultationModel.STATUS_IN_PROGRESS) 
                          ? _buildBottomAppBar() 
                          : null,
    );
  }
  
  Widget _buildBottomAppBar() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    return BottomAppBar(
      color: isDarkMode ? Colors.grey[850] : Colors.white,
      elevation: 8,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: ElevatedButton.icon(
          onPressed: _isEndingConsultation ? null : _endConsultation,
          icon: Icon(Icons.check_circle),
          label: Text('إنهاء الاستشارة'),
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(vertical: 12),
            disabledBackgroundColor: primaryColor.withOpacity(0.6),
          ),
        ),
      ),
    );
  }
}