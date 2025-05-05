import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class EngineerDebugPage extends StatefulWidget {
  const EngineerDebugPage({Key? key}) : super(key: key);

  @override
  State<EngineerDebugPage> createState() => _EngineerDebugPageState();
}

class _EngineerDebugPageState extends State<EngineerDebugPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _engineersArabic = [];
  List<Map<String, dynamic>> _engineersEnglish = [];

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Get all users
      final allUsersSnapshot = await _firestore.collection('users').get();
      _allUsers = allUsersSnapshot.docs.map((doc) => {
        'id': doc.id,
        ...doc.data(),
      }).toList();

      // Get engineers with Arabic type
      final arabicSnapshot = await _firestore
          .collection('users')
          .where('userType', isEqualTo: 'مهندس زراعي')
          .get();
      _engineersArabic = arabicSnapshot.docs.map((doc) => {
        'id': doc.id,
        ...doc.data(),
      }).toList();

      // Get engineers with English type
      final englishSnapshot = await _firestore
          .collection('users')
          .where('userType', isEqualTo: 'agricultural_engineer')
          .get();
      _engineersEnglish = englishSnapshot.docs.map((doc) => {
        'id': doc.id,
        ...doc.data(),
      }).toList();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تشخيص المهندسين الزراعيين'),
      ),
      body: _isLoading
          ? const Center(child: PlantLoadingIndicator(),)
          : RefreshIndicator(
              onRefresh: _fetchData,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ملخص المستخدمين',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('إجمالي المستخدمين: ${_allUsers.length}'),
                            Text('المهندسين باللغة العربية: ${_engineersArabic.length}'),
                            Text('المهندسين باللغة الإنجليزية: ${_engineersEnglish.length}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'أنواع المستخدمين الموجودة',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildUserTypesList(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'تفاصيل المهندسين',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    
                    if (_engineersArabic.isEmpty && _engineersEnglish.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'لا يوجد مهندسين زراعيين مسجلين',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      )
                    else
                      ..._buildEngineerCards(),
                    
                    const SizedBox(height: 24),
                    
                    // Add Engineer Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _createSampleEngineer,
                        icon: const Icon(Icons.add),
                        label: const Text('إنشاء مهندس للاختبار'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildUserTypesList() {
    // Extract unique user types
    final Set<String> userTypes = {};
    for (final user in _allUsers) {
      if (user.containsKey('userType') && user['userType'] != null) {
        userTypes.add(user['userType'].toString());
      }
    }

    if (userTypes.isEmpty) {
      return const Text('لا توجد أنواع مستخدمين محددة');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: userTypes.map((type) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $type'),
        );
      }).toList(),
    );
  }

  List<Widget> _buildEngineerCards() {
    final List<Widget> cards = [];
    
    // Add cards for Arabic engineers
    for (final engineer in _engineersArabic) {
      cards.add(
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  engineer['username'] ?? 'بدون اسم',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text('ID: ${engineer['id']}'),
                Text('النوع: ${engineer['userType']}'),
                if (engineer.containsKey('email'))
                  Text('البريد: ${engineer['email']}'),
              ],
            ),
          ),
        ),
      );
    }
    
    // Add cards for English engineers
    for (final engineer in _engineersEnglish) {
      // Skip if already included (same ID)
      if (_engineersArabic.any((e) => e['id'] == engineer['id'])) {
        continue;
      }
      
      cards.add(
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  engineer['username'] ?? 'بدون اسم',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text('ID: ${engineer['id']}'),
                Text('النوع: ${engineer['userType']}'),
                if (engineer.containsKey('email'))
                  Text('البريد: ${engineer['email']}'),
              ],
            ),
          ),
        ),
      );
    }
    
    return cards;
  }

  Future<void> _createSampleEngineer() async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('جاري إنشاء مهندس للاختبار...'),
          duration: Duration(seconds: 1),
        ),
      );
      
      // Create a sample engineer with Arabic type
      final docRef = await _firestore.collection('users').add({
        'username': 'مهندس اختبار ${DateTime.now().millisecondsSinceEpoch}',
        'userType': 'مهندس زراعي',
        'email': 'test_engineer_${DateTime.now().millisecondsSinceEpoch}@example.com',
        'createdAt': FieldValue.serverTimestamp(),
      });
      
      // Refresh the data
      await _fetchData();
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم إنشاء مهندس اختبار بنجاح!\nID: ${docRef.id}'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل إنشاء مهندس: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}