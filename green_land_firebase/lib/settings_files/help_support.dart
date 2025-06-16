import 'package:flutter/material.dart';
import 'package:green_land_firebase/message_and_chat/tawk_test.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpSupportPage extends StatefulWidget {
  const HelpSupportPage({Key? key}) : super(key: key);

  @override
  State<HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<HelpSupportPage> {
  // FAQ expansion state
  final List<bool> _isExpanded = List.generate(5, (index) => false);

  @override
  Widget build(BuildContext context) {
    // Theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final dividerColor = isDarkMode ? Colors.grey[700] : Colors.grey[200];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: Text(
          'المساعدة والدعم',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildContactSection(context, primaryColor, cardColor!, textColor, secondaryTextColor, dividerColor),
            SizedBox(height: 24),
            _buildFaqSection(context, primaryColor, cardColor, textColor, secondaryTextColor, dividerColor),
            SizedBox(height: 24),
            _buildHelpfulResourcesSection(context, primaryColor, cardColor, textColor, secondaryTextColor, dividerColor),
          ],
        ),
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

  Widget _buildContactSection(BuildContext context, Color primaryColor, Color cardColor, 
      Color textColor, Color? secondaryTextColor, Color? dividerColor) {
    // Your Tawk.to direct chat link
    final String tawkDirectChatLink = 'https://tawk.to/chat/6817645aee59f1190ddaf6a0/1iqdm00kf';
    
    // Get current user information if available
    final String? userName = 'محمد أحمد'; // Replace with actual user name from your auth system
    final String? userEmail = 'user@example.com'; // Replace with actual user email
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('تواصل معنا', primaryColor),
        Container(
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
              _buildContactTile(
                icon: Icons.email_outlined,
                title: 'البريد الإلكتروني',
                subtitle: 'support@greenland.com',
                onTap: () => _launchEmail('support@greenland.com'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildContactTile(
                icon: Icons.phone_outlined,
                title: 'الهاتف',
                subtitle: '+966 123 456 789',
                onTap: () => _launchPhone('+966123456789'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildContactTile(
                icon: Icons.chat_bubble_outline,
                title: 'الدردشة المباشرة',
                subtitle: 'متاحة من 9 صباحًا حتى 5 مساءً',
                onTap: () {
                  // Launch the TawkChatScreen with the direct chat link and user info
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => TawkChatScreen(
                        directChatLink: tawkDirectChatLink,
                        visitorName: userName,
                        visitorEmail: userEmail,
                      ),
                    ),
                  );
                },
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildContactTile(
                icon: Icons.message_outlined,
                title: 'واتساب',
                subtitle: '+966 123 456 789',
                onTap: () => _launchWhatsApp('+966123456789'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFaqSection(BuildContext context, Color primaryColor, Color cardColor, 
      Color textColor, Color? secondaryTextColor, Color? dividerColor) {
    final List<Map<String, String>> faqItems = [
      {
        'question': 'كيف يمكنني الحصول على استشارة زراعية؟',
        'answer': 'يمكنك الحصول على استشارة زراعية من خلال تعبئة نموذج الاستشارة في صفحة الاستشارات، أو التواصل مباشرة مع أحد خبرائنا عبر الدردشة المباشرة أو الواتساب.'
      },
      {
        'question': 'ما هي مواعيد العمل للدعم الفني؟',
        'answer': 'يعمل فريق الدعم الفني من الأحد إلى الخميس من الساعة 9 صباحًا حتى 5 مساءً بتوقيت المملكة العربية السعودية.'
      },
      {
        'question': 'هل يمكنني استشارة خبير زراعي محدد؟',
        'answer': 'نعم، يمكنك اختيار الخبير الزراعي المناسب لاحتياجاتك من خلال قسم الخبراء في التطبيق، ويمكنك طلب استشارة مباشرة معه.'
      },
      {
        'question': 'كم تكلفة الاستشارة الزراعية؟',
        'answer': 'تختلف تكلفة الاستشارات الزراعية حسب نوع الاستشارة ومدتها. يمكنك الاطلاع على قائمة الأسعار في قسم الاستشارات، كما نقدم استشارات مجانية مبسطة.'
      },
      {
        'question': 'كيف يمكنني متابعة المشاكل التي تواجه محاصيلي؟',
        'answer': 'يمكنك إنشاء سجل للمحاصيل الخاصة بك في التطبيق، وإضافة صور ومعلومات عن أي مشاكل تواجهها. سيقوم خبراؤنا بمتابعة الحالة وتقديم النصائح المناسبة.'
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('الأسئلة الشائعة', primaryColor),
        Container(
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
          child: ExpansionPanelList(
            elevation: 0,
            expandedHeaderPadding: EdgeInsets.zero,
            dividerColor: dividerColor,
            expansionCallback: (int index, bool isExpanded) {
              setState(() {
                _isExpanded[index] = !isExpanded;
              });
            },
            children: faqItems.asMap().entries.map((entry) {
              int index = entry.key;
              Map<String, String> item = entry.value;
              return ExpansionPanel(
                headerBuilder: (BuildContext context, bool isExpanded) {
                  return ListTile(
                    title: Text(
                      item['question'] ?? '',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: textColor,
                      ),
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  );
                },
                body: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      item['answer'] ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        color: secondaryTextColor,
                      ),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
                isExpanded: _isExpanded[index],
                canTapOnHeader: true,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildHelpfulResourcesSection(BuildContext context, Color primaryColor, Color cardColor, 
      Color textColor, Color? secondaryTextColor, Color? dividerColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('موارد مفيدة', primaryColor),
        Container(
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
              _buildResourceTile(
                icon: Icons.book_outlined,
                title: 'دليل المستخدم',
                onTap: () => _launchUrl('https://greenland.com/user-guide'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.video_library_outlined,
                title: 'فيديوهات تعليمية',
                onTap: () => _launchUrl('https://greenland.com/tutorials'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.forum_outlined,
                title: 'منتدى المجتمع الزراعي',
                onTap: () => _launchUrl('https://community.greenland.com'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.eco_outlined,
                title: 'مقالات عن الزراعة المستدامة',
                onTap: () => _launchUrl('https://greenland.com/sustainable-farming'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.calendar_month_outlined,
                title: 'التقويم الزراعي الموسمي',
                onTap: () => _launchUrl('https://greenland.com/seasonal-calendar'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.water_drop_outlined,
                title: 'دليل الري الذكي',
                onTap: () => _launchUrl('https://greenland.com/smart-irrigation'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.privacy_tip_outlined,
                title: 'سياسة الخصوصية',
                onTap: () => _launchUrl('https://greenland.com/privacy-policy'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
              _buildDivider(dividerColor),
              _buildResourceTile(
                icon: Icons.description_outlined,
                title: 'شروط الاستخدام',
                onTap: () => _launchUrl('https://greenland.com/terms-of-service'),
                primaryColor: primaryColor,
                textColor: textColor,
                secondaryTextColor: secondaryTextColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContactTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color primaryColor,
    required Color textColor,
    required Color? secondaryTextColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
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
          color: secondaryTextColor,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: secondaryTextColor,
      ),
      onTap: onTap,
      contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    );
  }

  Widget _buildResourceTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required Color primaryColor,
    required Color textColor,
    required Color? secondaryTextColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: secondaryTextColor,
      ),
      onTap: onTap,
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

  Future<void> _launchEmail(String email) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {
        'subject': 'استفسار من تطبيق Green Land',
      },
    );
    
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    }
  }

  Future<void> _launchPhone(String phone) async {
    final Uri phoneUri = Uri(
      scheme: 'tel',
      path: phone,
    );
    
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    }
  }

  Future<void> _launchWhatsApp(String phone) async {
    final Uri whatsappUri = Uri.parse('https://wa.me/$phone?text=مرحبًا، أحتاج إلى مساعدة في تطبيق Green Land الزراعي');
    
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}