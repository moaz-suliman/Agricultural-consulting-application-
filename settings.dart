import 'package:flutter/material.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  _SettingsPageState createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _isDarkTheme = false; // Dark Theme toggle state
  TextEditingController _searchController = TextEditingController();
  List<String> _settingsOptions = [
    'تعديل الملف الشخصي',
    'اللغة',
    'الوضع الداكن',
    'الدعم',
    'الإشعارات',
    'سياسة الخصوصية'
  ];
  List<String> _filteredOptions = [];

  @override
  void initState() {
    super.initState();
    _filteredOptions = List.from(_settingsOptions); // Initialize with all options
    _searchController.addListener(_filterSearchResults); // Listen to search bar input
  }

  void _filterSearchResults() {
    setState(() {
      _filteredOptions = _settingsOptions
          .where((option) => option.contains(_searchController.text))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(0xFF5D8736), // Main Green Color
        title: Text(
          'الإعدادات',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.notifications),
            onPressed: () {
              // Handle notifications
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'ابحث عن شيء...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            SizedBox(height: 20),

            // Settings Options List with filtered results
            Expanded(
              child: ListView.builder(
                itemCount: _filteredOptions.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: Icon(Icons.settings),
                    title: Text(_filteredOptions[index]),
                    onTap: () {
                      // Handle navigation for each setting option
                      if (_filteredOptions[index] == 'الوضع الداكن') {
                        // Dark Mode toggle section
                        setState(() {
                          _isDarkTheme = !_isDarkTheme;
                        });
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
