import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/services/notification_service.dart';

class NotificationTestScreen extends StatefulWidget {
  @override
  _NotificationTestScreenState createState() => _NotificationTestScreenState();
}

class _NotificationTestScreenState extends State<NotificationTestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _selectedType = 'general';
  bool _isSending = false;
  
  final List<Map<String, dynamic>> _notificationTypes = [
    {'type': 'general', 'label': 'General'},
    {'type': 'message', 'label': 'Message'},
    {'type': 'like', 'label': 'Like'},
    {'type': 'comment', 'label': 'Comment'},
    {'type': 'follow', 'label': 'Follow'},
  ];
  
  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }
  
  Future<void> _sendTestNotification() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _isSending = true;
    });
    
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('You must be logged in to send notifications')),
        );
        return;
      }
      
      await NotificationService().sendNotification(
        userId: currentUser.uid, // Send to yourself for testing
        title: _titleController.text,
        body: _bodyController.text,
        type: _selectedType,
        senderId: currentUser.uid,
        senderName: currentUser.displayName ?? 'User',
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Test notification sent!')),
      );
      
      // Clear form
      _titleController.clear();
      _bodyController.clear();
      
    } catch (e) {
      print('Error sending test notification: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send notification: $e')),
      );
    } finally {
      setState(() {
        _isSending = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Test Notifications'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Send a test notification to yourself',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 24),
              
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Notification Title',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              TextFormField(
                controller: _bodyController,
                decoration: InputDecoration(
                  labelText: 'Notification Body',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a body';
                  }
                  return null;
                },
                maxLines: 3,
              ),
              SizedBox(height: 16),
              
// Update the DropdownButtonFormField code
DropdownButtonFormField<String>(
  value: _selectedType,
  decoration: InputDecoration(
    labelText: 'Notification Type',
    border: OutlineInputBorder(),
  ),
  items: _notificationTypes.map<DropdownMenuItem<String>>((type) {
    // Explicitly specify the return type as DropdownMenuItem<String>
    return DropdownMenuItem<String>(
      value: type['type'] as String,
      child: Text(type['label'] as String),
    );
  }).toList(),
  onChanged: (value) {
    if (value != null) {
      setState(() {
        _selectedType = value;
      });
    }
  },
),

              SizedBox(height: 24),
              
              ElevatedButton(
                onPressed: _isSending ? null : _sendTestNotification,
                child: _isSending
                    ? CircularProgressIndicator(color: Colors.white)
                    : Text('SEND TEST NOTIFICATION'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
