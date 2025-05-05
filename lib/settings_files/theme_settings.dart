import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:green_land_firebase/wedgites/restart_wedgit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ThemeSettings extends StatefulWidget {
  final String currentTheme;
  final String currentAccentColor;
  final Function(String) onThemeChanged;
  final Function(String) onAccentColorChanged;

  const ThemeSettings({
    Key? key,
    required this.currentTheme,
    required this.currentAccentColor,
    required this.onThemeChanged,
    required this.onAccentColorChanged,
  }) : super(key: key);

  @override
  _ThemeSettingsState createState() => _ThemeSettingsState();
}

class _ThemeSettingsState extends State<ThemeSettings> {
  late String _selectedTheme;
  late String _selectedAccentColor;
  bool _isLoading = false;
  
  final List<Map<String, dynamic>> _themes = [
    {
      'id': 'light',
      'name': 'فاتح',
      'icon': Icons.light_mode,
    },
    {
      'id': 'dark',
      'name': 'داكن',
      'icon': Icons.dark_mode,
    },
    {
      'id': 'system',
      'name': 'حسب النظام',
      'icon': Icons.settings_suggest,
    },
  ];
  
  final List<Map<String, dynamic>> _accentColors = [
    {
      'id': 'green',
      'name': 'أخضر',
      'color': Colors.green,
    },
    {
      'id': 'blue',
      'name': 'أزرق',
      'color': Colors.blue,
    },
    {
      'id': 'purple',
      'name': 'بنفسجي',
      'color': Colors.purple,
    },
    {
      'id': 'orange',
      'name': 'برتقالي',
      'color': Colors.orange,
    },
    {
      'id': 'red',
      'name': 'أحمر',
      'color': Colors.red,
    },
  ];

  @override
  void initState() {
    super.initState();
    _selectedTheme = widget.currentTheme;
    _selectedAccentColor = widget.currentAccentColor;
  }

  void _updateSelection(String setting, String value) {
    setState(() {
      if (setting == 'theme') {
        _selectedTheme = value;
      } else if (setting == 'accentColor') {
        _selectedAccentColor = value;
      }
    });
  }

  // Improved save and restart method
  Future<void> _saveSettingsAndRestartApp() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // First update callbacks to parent widget
      widget.onThemeChanged(_selectedTheme);
      widget.onAccentColorChanged(_selectedAccentColor);
      
      // Save to SharedPreferences immediately for quick access
      await _saveToLocalStorage();
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تحديث إعدادات السمة بنجاح'),
          duration: Duration(milliseconds: 1000),
        ),
      );
      
      // Use a very short delay before restarting to let the SnackBar appear
      await Future.delayed(Duration(milliseconds: 100));
      
      // Save to Firestore in the background (no need to wait)
      _saveToFirestoreBackground();
      
      // Pop back to previous screen before restarting to avoid stuck loading screen
      Navigator.of(context).pop();
      
      // Very short delay to allow navigation to complete
      await Future.delayed(Duration(milliseconds: 50));
      
      // Restart the app
      RestartWidget.restartApp(context);
    } catch (e) {
      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحديث إعدادات السمة: $e')),
      );
      
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  // Save to local storage (synchronous)
  Future<void> _saveToLocalStorage() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _selectedTheme);
    await prefs.setString('accentColor', _selectedAccentColor);
  }
  
  // Save to Firestore in background (don't wait for completion)
  void _saveToFirestoreBackground() {
    // Get current user
    final User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('settings')
          .doc('theme')
          .set({
        'theme': _selectedTheme,
        'accentColor': _selectedAccentColor,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((error) {
        print('Error saving settings to Firestore: $error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get the current theme mode
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'إعدادات السمة',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PlantLoadingIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'جاري تطبيق الإعدادات...',
                    style: TextStyle(
                      fontSize: 16,
                      color: isDarkMode ? Colors.white70 : Colors.black54,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle('وضع السمة'),
                  _buildThemeSelector(isDarkMode),
                  SizedBox(height: 24),
                  _buildSectionTitle('لون التمييز'),
                  _buildAccentColorSelector(isDarkMode),
                  SizedBox(height: 24),
                  _buildPreviewSection(isDarkMode),
                  SizedBox(height: 24),
                  Center(
                    child: ElevatedButton(
                      onPressed: _saveSettingsAndRestartApp,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 24.0),
                        child: Text(
                          'تطبيق التغييرات',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).primaryColor,
        ),
      ),
    );
  }

  Widget _buildThemeSelector(bool isDarkMode) {
    return Container(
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
      child: ListView.separated(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        itemCount: _themes.length,
        separatorBuilder: (context, index) => Divider(
          height: 1,
          thickness: 1,
          indent: 20,
          endIndent: 20,
          color: isDarkMode ? Colors.grey[700] : Colors.grey[200],
        ),
        itemBuilder: (context, index) {
          final theme = _themes[index];
          final isSelected = theme['id'] == _selectedTheme;
          
          return RadioListTile<String>(
            title: Row(
              children: [
                Icon(
                  theme['icon'],
                  color: isSelected ? Theme.of(context).primaryColor : Colors.grey,
                ),
                SizedBox(width: 12),
                Text(
                  theme['name'],
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
            value: theme['id'],
            groupValue: _selectedTheme,
            activeColor: Theme.of(context).primaryColor,
            onChanged: (value) {
              if (value != null) {
                _updateSelection('theme', value);
              }
            },
            contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          );
        },
      ),
    );
  }

  Widget _buildAccentColorSelector(bool isDarkMode) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Text(
              'اختر لون التمييز للتطبيق',
              style: TextStyle(
                fontSize: 16,
                color: isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ),
          SizedBox(height: 16),
          Container(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16),
              itemCount: _accentColors.length,
              itemBuilder: (context, index) {
                final color = _accentColors[index];
                final isSelected = color['id'] == _selectedAccentColor;
                
                return GestureDetector(
                  onTap: () {
                    _updateSelection('accentColor', color['id']);
                  },
                  child: Container(
                    width: 60,
                    margin: EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: color['color'],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: color['color'].withOpacity(0.6),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check,
                            color: Colors.white,
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewSection(bool isDarkMode) {
    // Get the selected color from the accent colors list
    Color selectedColor = _accentColors
        .firstWhere((color) => color['id'] == _selectedAccentColor)['color'];
    
    // Determine the preview theme based on selection
    bool previewIsDarkMode = _selectedTheme == 'dark' || 
        (_selectedTheme == 'system' && isDarkMode);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('معاينة'),
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: previewIsDarkMode ? Colors.grey[850] : Colors.white,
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
                leading: Icon(
                  Icons.eco_rounded,
                  color: selectedColor,
                  size: 30,
                ),
                title: Text(
                  'عنوان العنصر',
                  style: TextStyle(
                    color: previewIsDarkMode ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'وصف العنصر هنا',
                  style: TextStyle(
                    color: previewIsDarkMode ? Colors.white70 : Colors.black54,
                  ),
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  color: previewIsDarkMode ? Colors.white70 : Colors.black54,
                  size: 16,
                ),
              ),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {},
                child: Text(
                  'زر التطبيق',
                  style: TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: selectedColor,
                  padding: EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}