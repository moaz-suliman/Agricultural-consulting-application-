import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/main.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';


class ThemeSettings extends StatefulWidget {
  const ThemeSettings({Key? key, required String currentAccentColor, required String currentTheme, required Future<Null> Function(String newTheme) onThemeChanged, required Future<Null> Function(String newColor) onAccentColorChanged}) : super(key: key);

  @override
  _ThemeSettingsState createState() => _ThemeSettingsState();
}

class _ThemeSettingsState extends State<ThemeSettings> {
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

  // **FIXED: Use the provider directly instead of callbacks**
  Future<void> _saveSettingsAndApply() async {
    final settingsProvider = Provider.of<UserSettingsProvider>(context, listen: false);
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Get current user
      final User? user = FirebaseAuth.instance.currentUser;
      
      // Save to provider (this will trigger notifyListeners automatically)
      settingsProvider.updateSettings(
        themeMode: settingsProvider.themeMode,
        accentColor: settingsProvider.accentColor,
      );
      
      // Save to Firestore if user is logged in
      if (user != null) {
        await settingsProvider.saveSettingsToFirestore(user.uid);
      }
      
      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحديث إعدادات السمة بنجاح'),
            duration: Duration(milliseconds: 1500),
          ),
        );
      }
      
      // **OPTIMIZATION: No need to restart app, theme changes automatically**
      
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء تحديث إعدادات السمة: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // **FIXED: Consume the provider directly**
    return Consumer<UserSettingsProvider>(
      builder: (context, settingsProvider, child) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'إعدادات السمة',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            elevation: 0,
          ),
          body: _isLoading
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PlantLoadingIndicator(),
                      SizedBox(height: 16),
                      Text(
                        'جاري تطبيق الإعدادات...',
                        style: TextStyle(fontSize: 16),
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
                      _buildThemeSelector(isDarkMode, settingsProvider),
                      const SizedBox(height: 24),
                      _buildSectionTitle('لون التمييز'),
                      _buildAccentColorSelector(isDarkMode, settingsProvider),
                      const SizedBox(height: 24),
                      _buildPreviewSection(isDarkMode, settingsProvider),
                      const SizedBox(height: 24),
                      Center(
                        child: ElevatedButton(
                          onPressed: _saveSettingsAndApply,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12.0, horizontal: 24.0),
                            child: Text(
                              'تطبيق التغييرات',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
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

  Widget _buildThemeSelector(bool isDarkMode, UserSettingsProvider provider) {
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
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
          final isSelected = theme['id'] == provider.themeMode;
          
          return RadioListTile<String>(
            title: Row(
              children: [
                Icon(
                  theme['icon'],
                  color: isSelected ? Theme.of(context).primaryColor : Colors.grey,
                ),
                const SizedBox(width: 12),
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
            groupValue: provider.themeMode,
            activeColor: Theme.of(context).primaryColor,
            onChanged: (value) {
              if (value != null) {
                provider.updateSettings(themeMode: value);
              }
            },
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          );
        },
      ),
    );
  }

  Widget _buildAccentColorSelector(bool isDarkMode, UserSettingsProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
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
          const SizedBox(height: 16),
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _accentColors.length,
              itemBuilder: (context, index) {
                final color = _accentColors[index];
                final isSelected = color['id'] == provider.accentColor;
                
                return GestureDetector(
                  onTap: () {
                    provider.updateSettings(accentColor: color['id']);
                  },
                  child: Container(
                    width: 60,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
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
                        ? const Icon(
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

  Widget _buildPreviewSection(bool isDarkMode, UserSettingsProvider provider) {
    // Get the selected color from the accent colors list
    Color selectedColor = _accentColors
        .firstWhere((color) => color['id'] == provider.accentColor)['color'];
    
    // Determine the preview theme based on selection
    bool previewIsDarkMode = provider.themeMode == 'dark' || 
        (provider.themeMode == 'system' && isDarkMode);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('معاينة'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: previewIsDarkMode ? Colors.grey[850] : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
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
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: selectedColor,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'زر التطبيق',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}