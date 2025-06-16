import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AboutTab extends StatelessWidget {
  final String userId;
  final Color cardColor;
  final Color textColor;
  final Color? secondaryTextColor;

  const AboutTab({
    Key? key,
    required this.userId,
    required this.cardColor,
    required this.textColor,
    this.secondaryTextColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('users').doc(userId).snapshots(),
      builder: (context, snapshot) {
        Map<String, dynamic>? userData = {};
        
        if (snapshot.hasData && snapshot.data != null) {
          userData = snapshot.data!.data() as Map<String, dynamic>?;
        }
        
        if (userData == null) {
          userData = {};
        }
        
        // Check if the user is an agricultural engineer to display rating
        bool isAgriculturalEngineer = userData['userType'] == 'agricultural_engineer';
        double avgRating = 0.0;
        if (isAgriculturalEngineer && userData.containsKey('avgRating')) {
          avgRating = (userData['avgRating'] is num) 
              ? (userData['avgRating'] as num).toDouble() 
              : 0.0;
        }
        
        // Check for different field names to handle both naming conventions
        String username = userData['username'] ?? userData['name'] ?? userData['displayName'] ?? 'غير متوفر';
        String email = userData['email'] ?? 'غير متوفر';
        String phone = userData['phone'] ?? userData['phoneNumber'] ?? 'غير متوفر';
        String location = userData['location'] ?? 'غير متوفر';
        String bio = userData['bio'] ?? 'لا توجد معلومات';
        String interests = userData['interests'] ?? 'لم يتم تحديد اهتمامات';
        
        return SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoCard(
                'معلومات شخصية',
                [
                  {'icon': Icons.person, 'title': 'الاسم', 'value': username},
                  {'icon': Icons.email, 'title': 'البريد الإلكتروني', 'value': email},
                  {'icon': Icons.phone, 'title': 'رقم الهاتف', 'value': phone},
                  {'icon': Icons.location_on, 'title': 'الموقع', 'value': location},
                  if (isAgriculturalEngineer)
                    {'icon': Icons.star, 'title': 'التقييم', 'value': '${avgRating.toStringAsFixed(1)} / 5.0'},
                ],
                context,
              ),
              SizedBox(height: 16),
              _buildInfoCard(
                'نبذة',
                [
                  {'icon': Icons.info, 'title': 'السيرة الذاتية', 'value': bio},
                ],
                context,
              ),
              SizedBox(height: 16),
              _buildInfoCard(
                'الاهتمامات',
                [
                  {'icon': Icons.favorite, 'title': 'الاهتمامات', 'value': interests},
                ],
                context,
              ),
              
              // Add special section for agricultural engineers
              if (isAgriculturalEngineer) ...[
                SizedBox(height: 16),
                _buildInfoCard(
                  'معلومات الخبير الزراعي',
                  [
                    {'icon': Icons.agriculture, 'title': 'المجالات', 'value': userData['specialties'] ?? 'غير محدد'},
                    {'icon': Icons.timeline, 'title': 'سنوات الخبرة', 'value': userData['yearsOfExperience']?.toString() ?? 'غير محدد'},
                    {'icon': Icons.school, 'title': 'الشهادات', 'value': userData['certifications'] ?? 'غير محدد'},
                  ],
                  context,
                ),
              ],
            ],
          ),
        );
      }
    );
  }
  
  Widget _buildInfoCard(String title, List<Map<String, dynamic>> items, BuildContext context) {
    return Card(
      color: cardColor,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            Divider(),
            ...items.map((item) => Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(item['icon'] as IconData, color: secondaryTextColor, size: 20),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title'] as String,
                              style: TextStyle(
                                fontSize: 14,
                                color: secondaryTextColor,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              item['value'] as String,
                              style: TextStyle(
                                fontSize: 16,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}