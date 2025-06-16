// Create a new file named user_status_manager.dart in the services folder
// services/user_status_manager.dart

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class UserStatusManager {
  static final UserStatusManager _instance = UserStatusManager._internal();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _initialized = false;

  factory UserStatusManager() {
    return _instance;
  }

  UserStatusManager._internal();

  void initialize(BuildContext context) {
    if (_initialized) return;
    _initialized = true;

    // Set up app lifecycle listener to track when app is in foreground/background
    WidgetsBinding.instance.addObserver(_AppLifecycleObserver(this));

    // Set initial status when app starts
    updateUserStatus(true);
  }

  Future<void> updateUserStatus(bool isOnline) async {
    User? user = _auth.currentUser;
    if (user == null) return;

    try {
      await _firestore.collection('userStatus').doc(user.uid).set({
        'isOnline': isOnline,
        'lastActive': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      print('Error updating user status: $e');
    }
  }
}

class _AppLifecycleObserver extends WidgetsBindingObserver {
  final UserStatusManager _statusManager;

  _AppLifecycleObserver(this._statusManager);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App came to the foreground
      _statusManager.updateUserStatus(true);
    } else if (state == AppLifecycleState.paused ||
               state == AppLifecycleState.detached ||
               state == AppLifecycleState.inactive) {
      // App went to background or was closed
      _statusManager.updateUserStatus(false);
    }
  }
}