import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({Key? key}) : super(key: key);

  @override
  _AboutPageState createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String _appVersion = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
  }

  Future<void> _loadAppInfo() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        _appVersion = '${packageInfo.version} (${packageInfo.buildNumber})';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _appVersion = '1.0.0';
        _isLoading = false;
      });
    }
  }

  Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('لا يمكن فتح الرابط')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final secondaryTextColor = isDarkMode ? Colors.white70 : Colors.grey[600];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'عن التطبيق',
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(height: 20),
                  _buildAppLogo(primaryColor, cardColor!, textColor),
                  SizedBox(height: 24),
                  _buildAppInfo(cardColor, textColor, secondaryTextColor!, primaryColor),
                  SizedBox(height: 24),
                  _buildAppDescription(cardColor, textColor, secondaryTextColor, primaryColor),
                  SizedBox(height: 24),
                  _buildFeaturesList(cardColor, textColor, secondaryTextColor, primaryColor),
                  SizedBox(height: 24),
                  _buildSocialLinks(cardColor, primaryColor, textColor),
                  SizedBox(height: 24),
                  _buildLegalLinks(cardColor, textColor, secondaryTextColor, primaryColor, isDarkMode),
                  SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildAppLogo(Color primaryColor, Color cardColor, Color textColor) {
    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              Icons.eco,
              size: 60,
              color: primaryColor,
            ),
          ),
        ),
        SizedBox(height: 16),
        Text(
          'Green Land',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'الإصدار $_appVersion',
          style: TextStyle(
            fontSize: 16,
            color: textColor.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildAppInfo(Color cardColor, Color textColor, Color secondaryTextColor, Color primaryColor) {
    return Container(
      padding: EdgeInsets.all(16),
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
          _buildInfoRow(
            title: 'المطور',
            value: 'Green Land Team',
            secondaryTextColor: secondaryTextColor,
            textColor: textColor,
          ),
          SizedBox(height: 12),
          _buildInfoRow(
            title: 'البريد الإلكتروني',
            value: 'contact@greenland.com',
            secondaryTextColor: secondaryTextColor,
            textColor: textColor,
          ),
          SizedBox(height: 12),
          _buildInfoRow(
            title: 'الموقع الإلكتروني',
            value: 'www.greenland.com',
            isLink: true,
            onTap: () => _launchUrl('https://www.greenland.com'),
            secondaryTextColor: secondaryTextColor,
            textColor: textColor,
            primaryColor: primaryColor,
          ),
          SizedBox(height: 12),
          _buildInfoRow(
            title: 'تاريخ آخر تحديث',
            value: '15 أبريل 2023',
            secondaryTextColor: secondaryTextColor,
            textColor: textColor,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String title,
    required String value,
    bool isLink = false,
    VoidCallback? onTap,
    required Color secondaryTextColor,
    required Color textColor,
    Color? primaryColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            color: secondaryTextColor,
          ),
        ),
        isLink
            ? GestureDetector(
                onTap: onTap,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: primaryColor,
                    decoration: TextDecoration.underline,
                  ),
                ),
              )
            : Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
      ],
    );
  }

  Widget _buildAppDescription(Color cardColor, Color textColor, Color secondaryTextColor, Color primaryColor) {
    return Container(
      padding: EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'عن Green Land',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'تطبيق Green Land هو دليلك الشامل للعناية بالنباتات المنزلية. يساعدك التطبيق على تتبع نباتاتك وجدولة الري والتسميد والعناية بها بشكل منتظم. كما يوفر معلومات مفصلة عن مختلف أنواع النباتات وكيفية العناية بها في الظروف المختلفة.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: textColor.withOpacity(0.9),
            ),
            textAlign: TextAlign.justify,
          ),
          SizedBox(height: 16),
          Text(
            'تم تطوير التطبيق بواسطة فريق من المهندسين وخبراء البستنة لتقديم تجربة سهلة وممتعة للمستخدمين المهتمين بالنباتات، سواء كانوا مبتدئين أو محترفين.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: textColor.withOpacity(0.9),
            ),
            textAlign: TextAlign.justify,
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesList(Color cardColor, Color textColor, Color secondaryTextColor, Color primaryColor) {
    return Container(
      padding: EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'المميزات الرئيسية',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          SizedBox(height: 16),
          _buildFeatureItem(
            icon: Icons.eco,
            title: 'دليل النباتات',
            description: 'معلومات مفصلة عن مئات أنواع النباتات المنزلية',
            primaryColor: primaryColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          SizedBox(height: 12),
          _buildFeatureItem(
            icon: Icons.water_drop,
            title: 'تذكيرات الري',
            description: 'تنبيهات مخصصة لري نباتاتك في الوقت المناسب',
            primaryColor: primaryColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          SizedBox(height: 12),
          _buildFeatureItem(
            icon: Icons.calendar_today,
            title: 'جدولة العناية',
            description: 'تتبع جميع أنشطة العناية بالنباتات في مكان واحد',
            primaryColor: primaryColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          SizedBox(height: 12),
          _buildFeatureItem(
            icon: Icons.photo_camera,
            title: 'تتبع النمو',
            description: 'التقط صورًا لنباتاتك وتتبع نموها مع مرور الوقت',
            primaryColor: primaryColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          SizedBox(height: 12),
          _buildFeatureItem(
            icon: Icons.forum,
            title: 'مجتمع النباتات',
            description: 'تواصل مع محبي النباتات الآخرين وتبادل الخبرات',
            primaryColor: primaryColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String description,
    required Color primaryColor,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: primaryColor,
            size: 20,
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
              SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  fontSize: 14,
                  color: secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSocialLinks(Color cardColor, Color primaryColor, Color textColor) {
    return Container(
      padding: EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'تابعنا على',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildSocialButton(
                icon: Icons.facebook,
                onTap: () => _launchUrl('https://www.facebook.com/greenland'),
                primaryColor: primaryColor,
              ),
              _buildSocialButton(
                icon: Icons.camera_alt,
                onTap: () => _launchUrl('https://www.instagram.com/greenland'),
                primaryColor: primaryColor,
              ),
              _buildSocialButton(
                icon: Icons.message,
                onTap: () => _launchUrl('https://twitter.com/greenland'),
                primaryColor: primaryColor,
              ),
              
              _buildSocialButton(
                icon: Icons.play_arrow,
                onTap: () => _launchUrl('https://www.youtube.com/greenland'),
                primaryColor: primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color primaryColor,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: primaryColor.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: primaryColor,
          size: 24,
        ),
      ),
    );
  }

  Widget _buildLegalLinks(Color cardColor, Color textColor, Color secondaryTextColor, Color primaryColor, bool isDarkMode) {
    return Container(
      padding: EdgeInsets.all(16),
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
          _buildLegalLink(
            title: 'شروط الاستخدام',
            onTap: () => _launchUrl('https://www.greenland.com/terms'),
            textColor: textColor,
            isDarkMode: isDarkMode,
          ),
          SizedBox(height: 12),
          _buildLegalLink(
            title: 'سياسة الخصوصية',
            onTap: () => _launchUrl('https://www.greenland.com/privacy'),
            textColor: textColor,
            isDarkMode: isDarkMode,
          ),
          SizedBox(height: 12),
          _buildLegalLink(
            title: 'سياسة الاسترجاع',
            onTap: () => _launchUrl('https://www.greenland.com/refund'),
            textColor: textColor,
            isDarkMode: isDarkMode,
          ),
          SizedBox(height: 16),
          Text(
            'جميع الحقوق محفوظة © 2023 Green Land',
            style: TextStyle(
              fontSize: 14,
              color: secondaryTextColor,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLegalLink({
    required String title,
    required VoidCallback onTap,
    required Color textColor,
    required bool isDarkMode,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey[800] : Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: isDarkMode ? Colors.grey[400] : Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
}
