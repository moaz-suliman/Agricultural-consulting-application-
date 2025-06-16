import 'dart:convert';
import 'package:flutter/material.dart';

class DeepLinkService {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  
  // Handle deep link navigation based on notification payload
  static void handleDeepLink(String? payload) {
    if (payload == null || payload.isEmpty) return;
    
    try {
      final data = json.decode(payload);
      final type = data['type'];
      
      switch (type) {
        case 'استشارة':
        case 'تحديث_استشارة':
        case 'رسالة_استشارة':
          _handleConsultationDeepLink(data);
          break;
        default:
          // Default to notifications screen
          navigatorKey.currentState?.pushNamed('/notifications');
      }
    } catch (e) {
      print('خطأ في معالجة الرابط العميق: $e');
      // Default to notifications screen
      navigatorKey.currentState?.pushNamed('/notifications');
    }
  }
  
  // Handle consultation-related deep links
  static void _handleConsultationDeepLink(Map<String, dynamic> data) {
    final consultationId = data['actionData'];
    
    if (consultationId != null) {
      if (data['type'] == 'رسالة_استشارة') {
        // Go directly to chat screen
        navigatorKey.currentState?.pushNamed(
          '/consultation_chat',
          arguments: consultationId,
        );
      } else {
        // Go to consultation details screen
        navigatorKey.currentState?.pushNamed(
          '/consultation_details',
          arguments: consultationId,
        );
      }
    } else {
      // If no specific ID, go to consultations list
      navigatorKey.currentState?.pushNamed('/consultations');
    }
  }
  
  // Navigate to a specific route with path parameters
  static void navigateTo(String path) {
    if (path.startsWith('consultation/')) {
      final consultationId = path.split('/')[1];
      navigatorKey.currentState?.pushNamed(
        '/consultation_details',
        arguments: consultationId,
      );
    } else if (path.startsWith('chat/')) {
      final consultationId = path.split('/')[1];
      navigatorKey.currentState?.pushNamed(
        '/consultation_chat',
        arguments: consultationId,
      );
    } else {
      // Handle other routes
      navigatorKey.currentState?.pushNamed('/$path');
    }
  }
}