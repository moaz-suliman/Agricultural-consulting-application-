import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_app_badger/flutter_app_badger.dart';
import 'package:green_land_firebase/services/app_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({Key? key}) : super(key: key);

  @override
  _NotificationSettingsState createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  bool _isLoading = true;
  Map<String, dynamic> _preferences = {};
  late String userId;
  
  // Define notification types with their Arabic labels
  final Map<String, String> _notificationTypes = {
    'like': 'الإعجابات',
    'comment': 'التعليقات',
    'follow': 'المتابعين الجدد',
    'rating': 'التقييمات',
    'new_post': 'المنشورات الجديدة',
    'comment_like': 'الإعجاب بالتعليقات',
    'chat_message': 'الرسائل',
    'chat_image': 'الصور في المحادثات',
    'chat_file': 'الملفات في المحادثات',
    'consultation': 'الاستشارات الجديدة',
    'consultation_status': 'تحديثات الاستشارات',
    'consultation_message': 'رسائل الاستشارات',
  };
  
  // Define notification categories
  final Map<String, List<String>> _categories = {
    'التفاعلات الاجتماعية': ['like', 'comment', 'follow', 'rating', 'comment_like', 'new_post'],
    'المحادثات': ['chat_message', 'chat_image', 'chat_file'],
    'الاستشارات': ['consultation', 'consultation_status', 'consultation_message'],
  };

  // Sound options
  final List<String> _soundOptions = ['صوت افتراضي', 'صوت 1', 'صوت 2', 'صوت 3', 'بدون صوت'];
  String _selectedSound = 'صوت افتراضي';

  // Quiet hours
  bool _quietHoursEnabled = false;
  TimeOfDay _quietHoursStart = TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _quietHoursEnd = TimeOfDay(hour: 7, minute: 0);
  
  // Global notification setting
  bool _allNotificationsEnabled = true;
  
  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }
  
  Future<void> _loadPreferences() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      userId = _auth.currentUser?.uid ?? '';
      if (userId.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        return;
      }
      
      // Initialize default preferences for all notification types
      for (var type in _notificationTypes.keys) {
        _preferences[type] = {'enabled': true};
      }
      
      // Load preferences from Firestore
      final preferencesDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .get();
      
      if (preferencesDoc.exists) {
        final data = preferencesDoc.data() as Map<String, dynamic>;
        
        // Load global notification setting first
        _allNotificationsEnabled = data['allNotificationsEnabled'] ?? true;
        
        // Update preferences with stored values
        data.forEach((key, value) {
          if (_notificationTypes.containsKey(key)) {
            if (value is Map<String, dynamic>) {
              _preferences[key] = value;
            } else if (value is bool) {
              _preferences[key] = {'enabled': value};
            }
          }
        });
        
        // Load sound preference
        _selectedSound = data['sound'] ?? 'صوت افتراضي';
        
        // Load quiet hours preferences
        _quietHoursEnabled = data['quietHoursEnabled'] ?? false;
        
        if (data['quietHoursStart'] != null) {
          final parts = data['quietHoursStart'].split(':');
          if (parts.length == 2) {
            _quietHoursStart = TimeOfDay(
              hour: int.parse(parts[0]),
              minute: int.parse(parts[1]),
            );
          }
        }
        
        if (data['quietHoursEnd'] != null) {
          final parts = data['quietHoursEnd'].split(':');
          if (parts.length == 2) {
            _quietHoursEnd = TimeOfDay(
              hour: int.parse(parts[0]),
              minute: int.parse(parts[1]),
            );
          }
        }
      }
      
      // Debug print
      print('Loaded notification preferences: $_preferences');
      print('All notifications enabled: $_allNotificationsEnabled');
      
    } catch (e) {
      print('Error loading notification preferences: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحميل إعدادات الإشعارات: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  Future<void> _savePreferences() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Prepare data for saving
      Map<String, dynamic> data = {
        'sound': _selectedSound,
        'quietHoursEnabled': _quietHoursEnabled,
        'quietHoursStart': '${_quietHoursStart.hour}:${_quietHoursStart.minute}',
        'quietHoursEnd': '${_quietHoursEnd.hour}:${_quietHoursEnd.minute}',
        'allNotificationsEnabled': _allNotificationsEnabled,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      // Add all notification type preferences
      _preferences.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          data[key] = value;
        } else if (value is bool) {
          data[key] = value;
        }
      });
      
      // Debug print
      print('Saving notification preferences: $data');
      
      // Save to Firestore
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('notificationPreferences')
          .set(data, SetOptions(merge: true));
      
      // Update local badge count if all notifications are disabled
      if (!_allNotificationsEnabled) {
        await FlutterAppBadger.removeBadge();
      } else {
        // Refresh unread count
        await _refreshUnreadCount();
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ إعدادات الإشعارات بنجاح')),
      );
    } catch (e) {
      print('Error saving notification preferences: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء حفظ إعدادات الإشعارات: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  // Refresh unread notification count
  Future<void> _refreshUnreadCount() async {
    try {
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .where('recipientId', isEqualTo: userId)
          .get();
          
      final count = querySnapshot.docs.length;
      
      if (count > 0 && _allNotificationsEnabled) {
        await FlutterAppBadger.updateBadgeCount(count);
      } else {
        await FlutterAppBadger.removeBadge();
      }
    } catch (e) {
      print('Error refreshing badge count: $e');
    }
  }
  
  // Switch toggle handler for notification type
  void _toggleNotificationType(String type, bool value) {
    setState(() {
      if (_preferences[type] is Map<String, dynamic>) {
        (_preferences[type] as Map<String, dynamic>)['enabled'] = value;
      } else {
        _preferences[type] = {'enabled': value};
      }
    });
  }
  
  // Handle selecting time for quiet hours
  Future<void> _selectTime(BuildContext context, bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _quietHoursStart : _quietHoursEnd,
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            timePickerTheme: TimePickerThemeData(
              dayPeriodTextColor: Theme.of(context).primaryColor,
              hourMinuteTextColor: Theme.of(context).primaryColor,
              dayPeriodBorderSide: BorderSide(color: Theme.of(context).primaryColor),
            ),
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null) {
      setState(() {
        if (isStart) {
          _quietHoursStart = picked;
        } else {
          _quietHoursEnd = picked;
        }
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final dividerColor = isDarkMode ? Colors.grey[700] : Colors.grey[200];
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'إعدادات الإشعارات',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoCard(context, primaryColor, isDarkMode),
                  SizedBox(height: 24),
                  
                  // Global notification switch
                  _buildSectionTitle('الإشعارات', primaryColor),
                  _buildGlobalSwitch(cardColor, textColor, subtitleColor, primaryColor, dividerColor),
                  SizedBox(height: 24),
                  
                  // Notification Sound section
                  _buildSectionTitle('الصوت', primaryColor),
                  _buildSoundSelector(cardColor, textColor, subtitleColor, primaryColor, dividerColor),
                  SizedBox(height: 24),
                  
                  // Quiet Hours
                  _buildSectionTitle('ساعات الهدوء', primaryColor),
                  _buildQuietHours(cardColor, textColor, subtitleColor, primaryColor, dividerColor),
                  SizedBox(height: 24),
                  
                  // Notification categories
                  if (_allNotificationsEnabled) ...[
                    for (var category in _categories.entries) ...[
                      _buildSectionTitle(category.key, primaryColor),
                      _buildCategorySettings(category.value, cardColor, textColor, subtitleColor, primaryColor, dividerColor),
                      SizedBox(height: 24),
                    ],
                  ],
                  
                  // Debug button (for development only)
                  _buildDebugButton(primaryColor),
                  SizedBox(height: 16),
                  
                  // Save button
                  _buildSaveButton(primaryColor),
                  SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoCard(BuildContext context, Color primaryColor, bool isDarkMode) {
    final lightShade = isDarkMode 
        ? primaryColor.withOpacity(0.2) 
        : HSLColor.fromColor(primaryColor).withLightness(0.9).toColor();
    final borderColor = isDarkMode 
        ? primaryColor.withOpacity(0.3) 
        : HSLColor.fromColor(primaryColor).withLightness(0.8).toColor();
    final textColor = isDarkMode 
        ? Colors.white 
        : HSLColor.fromColor(primaryColor).withLightness(0.3).toColor();
    
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: lightShade,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            Icons.notifications_active,
            color: primaryColor,
            size: 24,
          ),
          SizedBox(width: 16),
          Expanded(
            child: Text(
              'يمكنك تخصيص إشعارات التطبيق حسب احتياجاتك. حدد أنواع الإشعارات التي ترغب في استلامها والأوقات التي تفضلها.',
              style: TextStyle(
                fontSize: 14,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color primaryColor) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
      ),
    );
  }

  Widget _buildGlobalSwitch(Color? cardColor, Color textColor, Color? subtitleColor, Color primaryColor, Color? dividerColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SwitchListTile(
        title: Text(
          'تفعيل الإشعارات',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
        subtitle: Text(
          'إظهار جميع إشعارات التطبيق',
          style: TextStyle(
            fontSize: 14,
            color: subtitleColor,
          ),
        ),
        value: _allNotificationsEnabled,
        onChanged: (value) {
          setState(() {
            _allNotificationsEnabled = value;
          });
        },
        activeColor: primaryColor,
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        secondary: Icon(
          Icons.notifications,
          color: _allNotificationsEnabled ? primaryColor : subtitleColor,
        ),
      ),
    );
  }

  Widget _buildSoundSelector(Color? cardColor, Color textColor, Color? subtitleColor, Color primaryColor, Color? dividerColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.volume_up, color: primaryColor),
            title: Text(
              'صوت الإشعارات',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
            subtitle: Text(
              'اختر صوت الإشعارات',
              style: TextStyle(
                fontSize: 14,
                color: subtitleColor,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              children: _soundOptions.map((sound) {
                return RadioListTile<String>(
                  title: Text(
                    sound,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15,
                    ),
                  ),
                  value: sound,
                  groupValue: _selectedSound,
                  activeColor: primaryColor,
                  onChanged: (value) {
                    setState(() {
                      _selectedSound = value!;
                    });
                  },
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8),
                );
              }).toList(),
            ),
          ),
          SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildQuietHours(Color? cardColor, Color textColor, Color? subtitleColor, Color primaryColor, Color? dividerColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          SwitchListTile(
            title: Text(
              'تفعيل ساعات الهدوء',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
            subtitle: Text(
              'لن تتلقى إشعارات خلال هذه الفترة',
              style: TextStyle(
                fontSize: 14,
                color: subtitleColor,
              ),
            ),
            value: _quietHoursEnabled,
            onChanged: (value) {
              setState(() {
                _quietHoursEnabled = value;
              });
            },
            activeColor: primaryColor,
            contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            secondary: Icon(
              Icons.nights_stay,
              color: _quietHoursEnabled ? primaryColor : subtitleColor,
            ),
          ),
          
          if (_quietHoursEnabled) ...[
            Divider(
              height: 1,
              thickness: 1,
              indent: 20,
              endIndent: 20,
              color: dividerColor,
            ),
            
            ListTile(
              title: Text(
                'وقت البدء',
                style: TextStyle(
                  fontSize: 16,
                  color: textColor,
                ),
              ),
              trailing: Text(
                _formatTimeOfDay(_quietHoursStart),
                style: TextStyle(
                  fontSize: 16,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () {
                _selectTime(context, true);
              },
              contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            ),
            
            Divider(
              height: 1,
              thickness: 1,
              indent: 20,
              endIndent: 20,
              color: dividerColor,
            ),
            
            ListTile(
              title: Text(
                'وقت الانتهاء',
                style: TextStyle(
                  fontSize: 16,
                  color: textColor,
                ),
              ),
              trailing: Text(
                _formatTimeOfDay(_quietHoursEnd),
                style: TextStyle(
                  fontSize: 16,
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () {
                _selectTime(context, false);
              },
              contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategorySettings(List<String> types, Color? cardColor, Color textColor, Color? subtitleColor, Color primaryColor, Color? dividerColor) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: types.asMap().entries.map((entry) {
          final index = entry.key;
          final type = entry.value;
          
          // Get enabled state, with fallback logic
          bool isEnabled = true;
          if (_preferences.containsKey(type)) {
            if (_preferences[type] is Map<String, dynamic>) {
              isEnabled = (_preferences[type] as Map<String, dynamic>)['enabled'] ?? true;
            } else if (_preferences[type] is bool) {
              isEnabled = _preferences[type];
            }
          }
          
          return Column(
            children: [
              SwitchListTile(
                title: Text(
                  _notificationTypes[type] ?? type,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                value: isEnabled,
                onChanged: (value) {
                  _toggleNotificationType(type, value);
                },
                activeColor: primaryColor,
                contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              ),
              
              if (index < types.length - 1)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 20,
                  endIndent: 20,
                  color: dividerColor,
                ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSaveButton(Color primaryColor) {
    return Container(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _savePreferences,
        child: Text(
          'حفظ الإعدادات',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          padding: EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
  
  // Debug button (for development only)
  Widget _buildDebugButton(Color primaryColor) {
    return Container(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () async {
          print('=== NOTIFICATION PREFERENCES DEBUG ===');
          
          // Check notification settings document
          final prefsDoc = await _firestore
              .collection('users')
              .doc(userId)
              .collection('settings')
              .doc('notificationPreferences')
              .get();
          
          if (prefsDoc.exists) {
            print('Notification preferences found: ${prefsDoc.data()}');
          } else {
            print('No notification preferences document found!');
          }
          
          // Test some notification types
          final notifService = AppNotificationService();
          final likeEnabled = await notifService.shouldSendNotification(userId, 'like');
          final commentEnabled = await notifService.shouldSendNotification(userId, 'comment');
          final followEnabled = await notifService.shouldSendNotification(userId, 'follow');
          
          print('Should send LIKE notifications: $likeEnabled');
          print('Should send COMMENT notifications: $commentEnabled');
          print('Should send FOLLOW notifications: $followEnabled');
          print('=== END DEBUG ===');
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.grey,
          padding: EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          'تشخيص الإشعارات',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.normal,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
  
  // Format TimeOfDay to a readable string
  String _formatTimeOfDay(TimeOfDay timeOfDay) {
    final hour = timeOfDay.hour.toString().padLeft(2, '0');
    final minute = timeOfDay.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}