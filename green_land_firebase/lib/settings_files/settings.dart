import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:green_land_firebase/settings_files/change_password.dart';
import 'package:green_land_firebase/settings_files/help_support.dart';
import 'package:green_land_firebase/settings_files/notification_settings.dart';
import 'package:green_land_firebase/settings_files/privacy_settings.dart';
import 'package:green_land_firebase/settings_files/profile_setting.dart';
import 'package:green_land_firebase/settings_files/theme_settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({Key? key}) : super(key: key);

  @override
  _SettingsPageState createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  String _themeMode = 'system';
  String _accentColor = 'green';
  String? _profileImageUrl;
  
  User? _currentUser;
  Map<String, dynamic> _userData = {};
  bool _isLoading = true;
  
  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      _currentUser = _auth.currentUser;
      
      // Load theme settings from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _themeMode = prefs.getString('themeMode') ?? 'system';
      _accentColor = prefs.getString('accentColor') ?? 'green';
      
      if (_currentUser != null) {
        // Fetch user settings from Firestore
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .get();
        
        if (userDoc.exists) {
          setState(() {
            _userData = userDoc.data() as Map<String, dynamic>;
            _profileImageUrl = _userData['profileImageUrl'];
          });
        }
        
        // Check for theme settings in Firestore
        try {
          DocumentSnapshot themeDoc = await _firestore
              .collection('users')
              .doc(_currentUser!.uid)
              .collection('settings')
              .doc('theme')
              .get();
          
          if (themeDoc.exists) {
            Map<String, dynamic> themeData = themeDoc.data() as Map<String, dynamic>;
            if (themeData.containsKey('theme')) {
              _themeMode = themeData['theme'];
              await prefs.setString('themeMode', _themeMode);
            }
            if (themeData.containsKey('accentColor')) {
              _accentColor = themeData['accentColor'];
              await prefs.setString('accentColor', _accentColor);
            }
          }
        } catch (e) {
          print('Error loading theme settings: $e');
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحميل البيانات: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _updateSetting(String setting, dynamic value) async {
    try {
      if (_currentUser != null) {
        await _firestore.collection('users').doc(_currentUser!.uid).update({
          setting: value,
        });
        
        setState(() {
          _userData[setting] = value;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحديث الإعدادات بنجاح')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحديث الإعدادات: $e')),
      );
    }
  }

  Future<void> _signOut() async {
    try {
      await _auth.signOut();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => LoginPage()),
        (route) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تسجيل الخروج: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Scaffold(
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[100],
      appBar: AppBar(
        title: Text(
          'الإعدادات',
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
                  _buildUserInfoSection(isDarkMode, primaryColor, screenWidth),
                  SizedBox(height: 24),
                  _buildSettingsSection(isDarkMode, primaryColor),
                  SizedBox(height: 24),
                  _buildPreferencesSection(isDarkMode, primaryColor),
                  SizedBox(height: 24),
                  _buildSupportSection(isDarkMode, primaryColor),
                  SizedBox(height: 24),
                  _buildSignOutButton(primaryColor),
                  SizedBox(height: 16),
                  _buildDeleteAccountButton(),
                ],
              ),
            ),
    );
  }

  Widget _buildUserInfoSection(bool isDarkMode, Color primaryColor, double screenWidth) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
        gradient: LinearGradient(
          colors: [
            primaryColor,
            primaryColor.withOpacity(0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          // Profile Image with curved container
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(3.0),
              child: _profileImageUrl != null && _profileImageUrl!.isNotEmpty
                ? ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: _profileImageUrl!,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                        child: Icon(
                          Icons.person,
                          size: 50,
                          color: primaryColor.withOpacity(0.5),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                        child: Icon(
                          Icons.error_outline,
                          size: 50,
                          color: Colors.red,
                        ),
                      ),
                    ),
                  )
                : CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.person,
                      size: 60,
                      color: primaryColor.withOpacity(0.7),
                    ),
                  ),
            ),
          ),
          SizedBox(height: 16),
          Text(
            _currentUser?.displayName ?? _userData['name'] ?? _currentUser?.email?.split('@')[0] ?? 'المستخدم',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [
                Shadow(
                  color: Colors.black26,
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
          SizedBox(height: 6),
          Text(
            _currentUser?.email ?? '',
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.9),
              fontWeight: FontWeight.w300,
            ),
          ),
          SizedBox(height: 20),
          Container(
            width: screenWidth * 0.6,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfileSetting(userData: {},),
                  ),
                ).then((_) => _loadUserData());
              },
              icon: Icon(Icons.edit, color: primaryColor),
              label: Text(
                'تعديل الملف الشخصي',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection(bool isDarkMode, Color primaryColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
          child: Text(
            'الإعدادات العامة',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey[850] : Colors.white,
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
              _buildSettingItem(
                icon: Icons.notifications_outlined,
                title: 'إعدادات الإشعارات',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => NotificationSettings(),
                    ),
                  ).then((_) => _loadUserData());
                },
                isDarkMode: isDarkMode,
              ),
              _buildDivider(isDarkMode),
              _buildSettingItem(
                icon: Icons.palette_outlined,
                title: 'السمة',
                subtitle: _themeMode == 'light'
                     ? 'فاتح'
                     : _themeMode == 'dark'
                         ? 'داكن'
                         : 'حسب النظام',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ThemeSettings(
                        currentTheme: _themeMode,
                        currentAccentColor: _accentColor,
                        onThemeChanged: (String newTheme) async {
                          // Save to SharedPreferences
                          SharedPreferences prefs = await SharedPreferences.getInstance();
                          await prefs.setString('themeMode', newTheme);
                          
                          // Save to Firestore if user is logged in
                          if (_currentUser != null) {
                            await _firestore
                                .collection('users')
                                .doc(_currentUser!.uid)
                                .collection('settings')
                                .doc('theme')
                                .set({
                              'theme': newTheme,
                            }, SetOptions(merge: true));
                          }
                          
                          setState(() {
                            _themeMode = newTheme;
                          });
                        },
                        onAccentColorChanged: (String newColor) async {
                          // Save to SharedPreferences
                          SharedPreferences prefs = await SharedPreferences.getInstance();
                          await prefs.setString('accentColor', newColor);
                          
                          // Save to Firestore if user is logged in
                          if (_currentUser != null) {
                            await _firestore
                                .collection('users')
                                .doc(_currentUser!.uid)
                                .collection('settings')
                                .doc('theme')
                                .set({
                              'accentColor': newColor,
                            }, SetOptions(merge: true));
                          }
                          
                          setState(() {
                            _accentColor = newColor;
                          });
                        },
                      ),
                    ),
                  ).then((_) => _loadUserData());
                },
                isDarkMode: isDarkMode,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreferencesSection(bool isDarkMode, Color primaryColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
          child: Text(
            'الخصوصية والأمان',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey[850] : Colors.white,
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
              _buildSettingItem(
                icon: Icons.privacy_tip_outlined,
                title: 'إعدادات الخصوصية',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PrivacySettings(),
                    ),
                  );
                },
                isDarkMode: isDarkMode,
              ),
              _buildDivider(isDarkMode),
              _buildSettingItem(
                icon: Icons.lock_reset_outlined,
                title: 'تغيير كلمة المرور',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChangePasswordPage(),
                    ),
                  );
                },
                isDarkMode: isDarkMode,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSupportSection(bool isDarkMode, Color primaryColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
          child: Text(
            'الدعم والمساعدة',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey[850] : Colors.white,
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
              _buildSettingItem(
                icon: Icons.help_outline,
                title: 'المساعدة والدعم',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => HelpSupportPage(),
                    ),
                  );
                },
                isDarkMode: isDarkMode,
              ),
              _buildDivider(isDarkMode),
              _buildSettingItem(
                icon: Icons.info_outline,
                title: 'عن التطبيق',
                onTap: () {
                  _showAboutDialog();
                },
                isDarkMode: isDarkMode,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSignOutButton(Color primaryColor) {
    return Container(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _signOut,
        icon: Icon(Icons.logout, color: Colors.white),
        label: Text(
          'تسجيل الخروج',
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

  Widget _buildDeleteAccountButton() {
    return Container(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: _showDeleteAccountConfirmation,
        icon: Icon(Icons.delete_forever, color: Colors.red),
        label: Text(
          'حذف الحساب',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
        ),
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    required bool isDarkMode,
    bool isLast = false,
  }) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).primaryColor),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: isDarkMode ? Colors.white : Colors.black87,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: isDarkMode ? Colors.white70 : Colors.grey,
              ),
            )
          : null,
      trailing: trailing ??
          Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: isDarkMode ? Colors.white70 : Colors.grey,
          ),
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    );
  }

  Widget _buildDivider(bool isDarkMode) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 20,
      endIndent: 20,
      color: isDarkMode ? Colors.grey[700] : Colors.grey[200],
    );
  }

  void _showAboutDialog() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
        title: Row(
          children: [
            Icon(Icons.eco_rounded, color: primaryColor),
            SizedBox(width: 8),
            Text(
              'عن التطبيق',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'تطبيق Green Land',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: primaryColor,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'الإصدار: 1.0.0',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
            SizedBox(height: 16),
            Text(
              'تطبيق Green Land هو منصة بيئية تهدف إلى تعزيز الوعي البيئي والمساهمة في الحفاظ على البيئة من خلال مبادرات مختلفة.',
              style: TextStyle(
                fontSize: 14,
                color: isDarkMode ? Colors.white70 : Colors.black87,
              ),
            ),
            SizedBox(height: 16),
            Text(
              '© 2025 Green Land. جميع الحقوق محفوظة.',
              style: TextStyle(
                fontSize: 12,
                color: isDarkMode ? Colors.white60 : Colors.grey,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'إغلاق',
              style: TextStyle(color: primaryColor),
            ),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  void _showDeleteAccountConfirmation() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
        title: Text(
          'حذف الحساب',
          style: TextStyle(
            color: isDarkMode ? Colors.white : Colors.black87,
          ),
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في حذف حسابك؟ هذا الإجراء لا يمكن التراجع عنه وسيؤدي إلى فقدان جميع بياناتك.',
          style: TextStyle(
            fontSize: 14,
            color: isDarkMode ? Colors.white70 : Colors.black87,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'إلغاء',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteAccount();
            },
            child: Text(
              'حذف الحساب',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Future<void> _deleteAccount() async {
    try {
      // Show password confirmation dialog
      final bool confirmed = await _showPasswordConfirmationDialog();
      
      if (!confirmed) return;
      
      User? user = _auth.currentUser;
      
      if (user != null) {
        // Delete user data from Firestore
        await _firestore.collection('users').doc(user.uid).delete();
        
        // Delete the user account
        await user.delete();
        
        // Navigate to login page
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => LoginPage()),
          (route) => false,
        );
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف الحساب بنجاح')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء حذف الحساب: $e')),
      );
    }
  }

  Future<bool> _showPasswordConfirmationDialog() async {
    final passwordController = TextEditingController();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    
    bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkMode ? Colors.grey[850] : Colors.white,
        title: Text(
          'تأكيد كلمة المرور',
          style: TextStyle(
            color: isDarkMode ? Colors.white : Colors.black87,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'يرجى إدخال كلمة المرور الحالية للتأكيد',
              style: TextStyle(
                fontSize: 14,
                color: isDarkMode ? Colors.white70 : Colors.black87,
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'كلمة المرور',
                labelStyle: TextStyle(color: primaryColor),
                filled: true,
                fillColor: isDarkMode ? Colors.grey[700] : Colors.grey[200],
                prefixIcon: Icon(Icons.lock, color: primaryColor),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: EdgeInsets.symmetric(vertical: 16),
              ),
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'إلغاء',
              style: TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () async {
              try {
                // Re-authenticate user
                AuthCredential credential = EmailAuthProvider.credential(
                  email: _currentUser!.email!,
                  password: passwordController.text,
                );
                
                await _currentUser!.reauthenticateWithCredential(credential);
                Navigator.pop(context, true);
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('كلمة المرور غير صحيحة')),
                );
                Navigator.pop(context, false);
              }
            },
            child: Text(
              'تأكيد',
              style: TextStyle(color: primaryColor),
            ),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
    
    return result ?? false;
  }
}