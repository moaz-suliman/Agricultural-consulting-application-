import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/app_notification_service.dart';

class NotificationBadge extends StatefulWidget { // Changed to StatefulWidget for better debugging
  final Widget child;
  final VoidCallback onTap;
  
  const NotificationBadge({
    Key? key,
    required this.child,
    required this.onTap,
  }) : super(key: key);

  @override
  State<NotificationBadge> createState() => _NotificationBadgeState();
}

class _NotificationBadgeState extends State<NotificationBadge> {
  int _unreadCount = 0;
  bool _isLoading = true;
  StreamSubscription? _subscription;
  final _service = AppNotificationService();

  @override
  void initState() {
    super.initState();
    _setupNotificationListener();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _setupNotificationListener() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      setState(() {
        _isLoading = false;
        _unreadCount = 0;
      });
      return;
    }

    // Direct Firestore query for more control and debugging
    final query = FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: userId)
        .where('isRead', isEqualTo: false);

    _subscription = query.snapshots().listen(
      (snapshot) {
        print('Notification query returned ${snapshot.docs.length} unread notifications');
        setState(() {
          _unreadCount = snapshot.docs.length;
          _isLoading = false;
        });
      },
      onError: (error) {
        print('Error getting notification count: $error');
        setState(() {
          _isLoading = false;
          _unreadCount = 0;
        });
      },
    );
  }

  // Helper method to manually check notification count for debugging
  Future<void> _checkNotificationCount() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      final count = await _service.getUnreadCount();
      print('Manual notification count check: $count');
      
      // Compare with our stream count
      print('Current stream count: $_unreadCount');
      
      // Only update if different (to avoid setState loop)
      if (count != _unreadCount) {
        setState(() {
          _unreadCount = count!;
        });
      }
    } catch (e) {
      print('Error in manual notification check: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Trigger manual check when widget builds (for debugging)
    // Remove this in production
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkNotificationCount();
    });

    if (_isLoading) {
      return IconButton(
        icon: widget.child,
        onPressed: widget.onTap,
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: widget.child,
          onPressed: () {
            // Reset badge when opening notifications (optional)
            widget.onTap();
          },
        ),
        if (_unreadCount > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(2.0),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Text(
                _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}