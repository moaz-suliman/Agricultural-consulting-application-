import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PrivacySettings extends StatefulWidget {
  const PrivacySettings({Key? key}) : super(key: key);

  @override
  _PrivacySettingsState createState() => _PrivacySettingsState();
}

class _PrivacySettingsState extends State<PrivacySettings> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  bool _isLoading = true;
  bool _locationSharing = true;
  bool _profileVisibility = true;
  bool _activityVisibility = true;
  bool _dataCollection = true;

  @override
  void initState() {
    super.initState();
    _loadPrivacySettings();
  }

  Future<void> _loadPrivacySettings() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        DocumentSnapshot doc = await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('settings')
            .doc('privacy')
            .get();
            
        if (doc.exists) {
          Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
          setState(() {
            _locationSharing = data['locationSharing'] ?? true;
            _profileVisibility = data['profileVisibility'] ?? true;
            _activityVisibility = data['activityVisibility'] ?? true;
            _dataCollection = data['dataCollection'] ?? true;
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحميل إعدادات الخصوصية: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _updatePrivacySetting(String setting, bool value) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('settings')
            .doc('privacy')
            .set({
          setting: value,
        }, SetOptions(merge: true));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحديث إعدادات الخصوصية: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final dividerColor = isDarkMode ? Colors.grey[700] : Colors.grey[200];
    final subtitleColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final dangerColor = Colors.red.shade400;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: Text(
          'إعدادات الخصوصية',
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
                  _buildInfoCard(primaryColor, isDarkMode),
                  SizedBox(height: 24),
                  _buildSectionTitle('إعدادات الخصوصية', primaryColor),
                  _buildSettingsCard([
                    _buildSwitchTile(
                      title: 'مشاركة الموقع',
                      subtitle: 'السماح للتطبيق بالوصول إلى موقعك',
                      value: _locationSharing,
                      onChanged: (value) {
                        setState(() {
                          _locationSharing = value;
                        });
                        _updatePrivacySetting('locationSharing', value);
                      },
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      primaryColor: primaryColor,
                    ),
                    _buildDivider(dividerColor),
                    _buildSwitchTile(
                      title: 'رؤية الملف الشخصي',
                      subtitle: 'السماح للمستخدمين الآخرين برؤية ملفك الشخصي',
                      value: _profileVisibility,
                      onChanged: (value) {
                        setState(() {
                          _profileVisibility = value;
                        });
                        _updatePrivacySetting('profileVisibility', value);
                      },
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      primaryColor: primaryColor,
                    ),
                    _buildDivider(dividerColor),
                    _buildSwitchTile(
                      title: 'رؤية النشاط',
                      subtitle: 'السماح للمستخدمين الآخرين برؤية نشاطك',
                      value: _activityVisibility,
                      onChanged: (value) {
                        setState(() {
                          _activityVisibility = value;
                        });
                        _updatePrivacySetting('activityVisibility', value);
                      },
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      primaryColor: primaryColor,
                    ),
                    _buildDivider(dividerColor),
                    _buildSwitchTile(
                      title: 'جمع البيانات',
                      subtitle: 'السماح للتطبيق بجمع بيانات الاستخدام لتحسين الخدمة',
                      value: _dataCollection,
                      onChanged: (value) {
                        setState(() {
                          _dataCollection = value;
                        });
                        _updatePrivacySetting('dataCollection', value);
                      },
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      primaryColor: primaryColor,
                    ),
                  ], cardColor, isDarkMode),
                  SizedBox(height: 24),
                  _buildDataSection(
                    primaryColor, 
                    cardColor, 
                    textColor, 
                    subtitleColor, 
                    dividerColor, 
                    dangerColor,
                    isDarkMode
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoCard(Color primaryColor, bool isDarkMode) {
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
            Icons.info_outline,
            color: primaryColor,
            size: 24,
          ),
          SizedBox(width: 16),
          Expanded(
            child: Text(
              'تحكم في كيفية استخدام بياناتك ومن يمكنه رؤية معلوماتك.',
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

  Widget _buildSettingsCard(List<Widget> children, Color? cardColor, bool isDarkMode) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDarkMode ? Colors.black26 : Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color textColor,
    required Color? subtitleColor,
    required Color primaryColor,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 14,
          color: subtitleColor,
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeColor: primaryColor,
      contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    );
  }

  Widget _buildDivider(Color? dividerColor) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 20,
      endIndent: 20,
      color: dividerColor,
    );
  }

  Widget _buildDataSection(
    Color primaryColor, 
    Color? cardColor, 
    Color textColor, 
    Color? subtitleColor, 
    Color? dividerColor, 
    Color dangerColor,
    bool isDarkMode
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('بياناتك', primaryColor),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: isDarkMode ? Colors.black26 : Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.download, color: primaryColor),
                title: Text(
                  'تنزيل بياناتك',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                subtitle: Text(
                  'احصل على نسخة من بياناتك في التطبيق',
                  style: TextStyle(
                    fontSize: 14,
                    color: subtitleColor,
                  ),
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: subtitleColor,
                ),
                onTap: () {
                  _showDownloadDataDialog(primaryColor, isDarkMode);
                },
                contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              ),
              _buildDivider(dividerColor),
              ListTile(
                leading: Icon(Icons.delete_outline, color: dangerColor),
                title: Text(
                  'حذف بياناتك',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: dangerColor,
                  ),
                ),
                subtitle: Text(
                  'حذف جميع بياناتك من التطبيق',
                  style: TextStyle(
                    fontSize: 14,
                    color: subtitleColor,
                  ),
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: subtitleColor,
                ),
                onTap: () {
                  _showDeleteDataDialog(primaryColor, dangerColor, isDarkMode);
                },
                contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDownloadDataDialog(Color primaryColor, bool isDarkMode) {
    final dialogBackgroundColor = isDarkMode ? Colors.grey[800] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final cancelColor = isDarkMode ? Colors.grey[400] : Colors.grey;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBackgroundColor,
        title: Text(
          'تنزيل بياناتك',
          style: TextStyle(color: textColor),
        ),
        content: Text(
          'سيتم إرسال نسخة من بياناتك إلى بريدك الإلكتروني المسجل. هل ترغب في المتابعة؟',
          style: TextStyle(fontSize: 14, color: textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'إلغاء',
              style: TextStyle(color: cancelColor),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('تم إرسال طلب تنزيل البيانات. ستصلك رسالة قريبًا.')),
              );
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
  }
    void _showDeleteDataDialog(Color primaryColor, Color dangerColor, bool isDarkMode) {
    final dialogBackgroundColor = isDarkMode ? Colors.grey[800] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final cancelColor = isDarkMode ? Colors.grey[400] : Colors.grey;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBackgroundColor,
        title: Text(
          'حذف بياناتك',
          style: TextStyle(color: textColor),
        ),
        content: Text(
          'هذا الإجراء سيؤدي إلى حذف جميع بياناتك من التطبيق ولا يمكن التراجع عنه. هل أنت متأكد من رغبتك في المتابعة؟',
          style: TextStyle(fontSize: 14, color: textColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'إلغاء',
              style: TextStyle(color: cancelColor),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('تم إرسال طلب حذف البيانات. سيتم معالجته قريبًا.')),
              );
            },
            child: Text(
              'حذف',
              style: TextStyle(color: dangerColor),
            ),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
