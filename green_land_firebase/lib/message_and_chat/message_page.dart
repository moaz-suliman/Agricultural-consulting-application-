import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/message_and_chat/chat_window.dart';

class MessagingPage extends StatefulWidget {
  const MessagingPage({super.key});

  @override
  _MessagingPageState createState() => _MessagingPageState();
}

class _MessagingPageState extends State<MessagingPage> {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  User? _currentUser;
  List<DocumentSnapshot> _searchResults = [];
  bool _isSearching = false;
  List<Map<String, dynamic>> _conversations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  // Get current user and fetch conversations
  Future<void> _getCurrentUser() async {
    _currentUser = _auth.currentUser;
    if (_currentUser != null) {
      await _fetchConversations();
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Fetch conversations from Firestore
  Future<void> _fetchConversations() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Fetch chats where current user is user1
      QuerySnapshot user1Chats = await _firestore
          .collection('chats')
          .where('user1Id', isEqualTo: _currentUser!.uid)
          .get();
      
      // Fetch chats where current user is user2
      QuerySnapshot user2Chats = await _firestore
          .collection('chats')
          .where('user2Id', isEqualTo: _currentUser!.uid)
          .get();
      List<Map<String, dynamic>> allConversations = [];
      
      // Process chats where current user is user1
      for (var chatDoc in user1Chats.docs) {
        var chatData = chatDoc.data() as Map<String, dynamic>;
        var otherUserId = chatData['user2Id'];
        
        try {
          var userData = await _firestore.collection('users').doc(otherUserId).get();
          if (userData.exists) {
            allConversations.add({
              'username': userData['username'] ?? 'Unknown User',
              'userId': otherUserId,
              'lastMessage': chatData['lastMessage'] ?? 'No messages yet',
              'lastTimestamp': chatData['lastTimestamp'],
              'chatId': chatDoc.id,
            });
          }
        } catch (e) {
          print('Error fetching user data: $e');
        }
      }
      
      // Process chats where current user is user2
      for (var chatDoc in user2Chats.docs) {
        var chatData = chatDoc.data() as Map<String, dynamic>;
        var otherUserId = chatData['user1Id'];
        
        try {
          var userData = await _firestore.collection('users').doc(otherUserId).get();
          if (userData.exists) {
            allConversations.add({
              'username': userData['username'] ?? 'Unknown User',
              'userId': otherUserId,
              'lastMessage': chatData['lastMessage'] ?? 'No messages yet',
              'lastTimestamp': chatData['lastTimestamp'],
              'chatId': chatDoc.id,
            });
          }
        } catch (e) {
          print('Error fetching user data: $e');
        }
      }
      // Sort by timestamp if available
      allConversations.sort((a, b) {
        var aTimestamp = a['lastTimestamp'];
        var bTimestamp = b['lastTimestamp'];
        
        if (aTimestamp == null && bTimestamp == null) return 0;
        if (aTimestamp == null) return 1;
        if (bTimestamp == null) return -1;
        
        return (bTimestamp as Timestamp).compareTo(aTimestamp as Timestamp);
      });
      setState(() {
        _conversations = allConversations;
        _isLoading = false;
      });
    } catch (e) {
      print('Error fetching conversations: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Function to generate chat ID based on two users
  String _getChatId(String user1Id, String user2Id) {
    return user1Id.compareTo(user2Id) < 0 ? '$user1Id-$user2Id' : '$user2Id-$user1Id';
  }

  // Function to start a chat with the selected user
  void _startChat(String otherUserId, String username) async {
    if (_currentUser == null) return;
    
    String chatId = _getChatId(_currentUser!.uid, otherUserId);
    // Show loading indicator
    setState(() {
      _isLoading = true;
    });
    try {
      // Check if chat already exists
      var chatDoc = await _firestore.collection('chats').doc(chatId).get();
      if (!chatDoc.exists) {
        // Create a new chat if it doesn't exist
        await _firestore.collection('chats').doc(chatId).set({
          'user1Id': _currentUser!.uid,
          'user2Id': otherUserId,
          'lastMessage': 'No messages yet',
          'lastTimestamp': FieldValue.serverTimestamp(),
        });
      }
      setState(() {
        _isLoading = false;
      });
      // Navigate to the chat window
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MessageWindow(
            chatId: chatId,
            otherUserId: otherUserId,
            username: username, userId: null, otherUserName: '',
          ),
        ),
      ).then((_) {
        // Refresh conversations when returning from chat window
        _fetchConversations();
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error starting chat: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error starting chat. Please try again.')),
      );
    }
  }

  // Function to handle search input and get users based on the query
  void _onSearchChanged() {
    if (_searchController.text.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }
    setState(() {
      _isSearching = true;
    });
    // Query the Firestore collection to get users that match the search
    _firestore
        .collection('users')
        .where('username', isGreaterThanOrEqualTo: _searchController.text)
        .where('username', isLessThanOrEqualTo: _searchController.text + '\uf8ff')
        .get()
        .then((snapshot) {
          setState(() {
            _searchResults = snapshot.docs;
            _isSearching = false;
          });
        })
        .catchError((error) {
          print('Error searching users: $error');
          setState(() {
            _isSearching = false;
          });
        });
  }

  // Format timestamp for display - Added this method
  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '';
    
    final now = DateTime.now();
    final date = timestamp.toDate();
    final difference = now.difference(date);
    
    if (difference.inDays > 0) {
      // If more than a day ago, show day
      if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        // Within a week, show the day name
        final weekdayName = _getWeekdayName(date.weekday);
        return weekdayName;
      } else {
        // More than a week, show date
        return '${date.day}/${date.month}';
      }
    } else if (difference.inHours > 0) {
      // If hours ago, show hours
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      // If minutes ago, show minutes
      return '${difference.inMinutes}m ago';
    } else {
      // Just now
      return 'Just now';
    }
  }

  // Helper method to get weekday name - Added this method
  String _getWeekdayName(int weekday) {
    switch (weekday) {
      case 1: return 'Monday';
      case 2: return 'Tuesday';
      case 3: return 'Wednesday';
      case 4: return 'Thursday';
      case 5: return 'Friday';
      case 6: return 'Saturday';
      case 7: return 'Sunday';
      default: return '';
    }
  }

  // Update the conversation list in MessagingPage to include user profile photos
  Widget _buildConversationList() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    final cardColor = isDarkMode ? Colors.grey[800] : Colors.white;
    
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: primaryColor));
    }
    if (_conversations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.message, size: 64, color: secondaryTextColor),
            SizedBox(height: 16),
            Text(
              'لا توجد محادثات',
              style: TextStyle(fontSize: 18, color: secondaryTextColor),
            ),
            SizedBox(height: 8),
            Text(
              'ابحث عن مستخدمين للبدء',
              style: TextStyle(fontSize: 14, color: secondaryTextColor),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      itemCount: _conversations.length,
      itemBuilder: (context, index) {
        final conversation = _conversations[index];
        final otherUserId = conversation['userId'] as String;
        
        return Card(
          color: cardColor,
          margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            leading: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(otherUserId)
                  .snapshots(),
              builder: (context, snapshot) {
                String? profileImageUrl;
                
                if (snapshot.hasData && snapshot.data != null) {
                  final userData = snapshot.data!.data() as Map<String, dynamic>?;
                  if (userData != null) {
                    profileImageUrl = userData['profileImageUrl'];
                  }
                }
                
                return CircleAvatar(
                  backgroundColor: primaryColor,
                  child: profileImageUrl != null && profileImageUrl.isNotEmpty
                    ? ClipOval(
                        child: CachedNetworkImage(
                          imageUrl: profileImageUrl,
                          fit: BoxFit.cover,
                          width: 40,
                          height: 40,
                          placeholder: (context, url) => CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                          errorWidget: (context, url, error) => Text(
                            conversation['username'].toString()[0].toUpperCase(),
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      )
                    : Text(
                        conversation['username'].toString()[0].toUpperCase(),
                        style: TextStyle(color: Colors.white),
                      ),
                );
              },
            ),
            title: Row(
              children: [
                Text(
                  conversation['username'] ?? 'Unknown User',
                  style: TextStyle(color: textColor),
                ),
                SizedBox(width: 8),
                // Online status indicator
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('userStatus')
                      .doc(otherUserId)
                      .snapshots(),
                  builder: (context, snapshot) {
                    bool isOnline = false;
                    
                    if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
                      final statusData = snapshot.data!.data() as Map<String, dynamic>?;
                      if (statusData != null) {
                        isOnline = statusData['isOnline'] ?? false;
                      }
                    }
                    
                    return isOnline
                      ? Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                        )
                      : SizedBox.shrink();
                  },
                ),
              ],
            ),
            subtitle: Text(
              conversation['lastMessage'] ?? 'No messages yet',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: secondaryTextColor),
            ),
            trailing: conversation['lastTimestamp'] != null
                ? Text(
                    _formatTimestamp(conversation['lastTimestamp']),
                    style: TextStyle(color: secondaryTextColor, fontSize: 12),
                  )
                : null,
            onTap: () {
              _startChat(
                conversation['userId'],
                conversation['username'] ?? 'Unknown User',
              );
            },
          ),
        );
      },
    );
  }

  // Also update the search results list to show user profile photos
  Widget _buildSearchResults() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[700];
    final cardColor = isDarkMode ? Colors.grey[800] : Colors.white;
    
    if (_isSearching) {
      return Center(child: CircularProgressIndicator(color: primaryColor));
    }
    if (_searchResults.isEmpty) {
      return Center(
        child: Text(
          'لا توجد نتائج',
          style: TextStyle(color: secondaryTextColor),
        ),
      );
    }
    
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        var user = _searchResults[index];
        var userData = user.data() as Map<String, dynamic>;
        // Skip displaying the current user in the search results
        if (user.id == _currentUser?.uid) {
          return SizedBox.shrink();
        }
        
        String? profileImageUrl = userData['profileImageUrl'];
        
        return Card(
          color: cardColor,
          margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: primaryColor,
              child: profileImageUrl != null && profileImageUrl.isNotEmpty
                ? ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: profileImageUrl,
                      fit: BoxFit.cover,
                      width: 40,
                      height: 40,
                      placeholder: (context, url) => CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                      errorWidget: (context, url, error) => Text(
                        (userData['username'] ?? '?')[0].toUpperCase(),
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  )
                : Text(
                    (userData['username'] ?? '?')[0].toUpperCase(),
                    style: TextStyle(color: Colors.white),
                  ),
            ),
            title: Text(
              userData['username'] ?? 'Unknown User',
              style: TextStyle(color: textColor),
            ),
            subtitle: Text(
              userData['email'] ?? 'No Email',
              style: TextStyle(color: secondaryTextColor),
            ),
            onTap: () {
              _startChat(user.id, userData['username'] ?? 'Unknown User');
            },
          ),
        );
      },
    );
  }

  // Main build method
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: Text('الرسائل'),
        // Add refresh button
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _fetchConversations,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'بحث عن مستخدمين...',
                hintStyle: TextStyle(color: isDarkMode ? Colors.grey[400] : Colors.grey[600]),
                prefixIcon: Icon(Icons.search, color: primaryColor),
                fillColor: isDarkMode ? Colors.grey[800] : Colors.white,
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: primaryColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: primaryColor, width: 2),
                ),
              ),
              style: TextStyle(color: textColor),
              onChanged: (query) {
                if (query.isEmpty) {
                  setState(() {
                    _isSearching = false;
                    _searchResults = [];
                  });
                } else {
                  _onSearchChanged();
                }
              },
            ),
          ),
          
          // Content area - either search results or conversation list
          Expanded(
            child: _searchController.text.isNotEmpty
                 ? _buildSearchResults()
                 : _buildConversationList(),
          ),
        ],
      ),
    );
  }
}