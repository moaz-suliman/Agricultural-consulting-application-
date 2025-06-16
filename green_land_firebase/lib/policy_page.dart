import 'package:flutter/material.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({Key? key}) : super(key: key);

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
          'سياسة الخصوصية',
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
            _buildHeader(context, primaryColor, cardColor!, textColor, secondaryTextColor),
            SizedBox(height: 24),
            _buildSection(
              context: context,
              title: 'مقدمة',
              content: 'نحن في Green Land نحترم خصوصيتك ونلتزم بحماية بياناتك الشخصية. توضح سياسة الخصوصية هذه كيفية جمع واستخدام وحماية معلوماتك الشخصية عند استخدام تطبيقنا.',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'البيانات التي نجمعها',
              content: 'نحن نجمع المعلومات التالية:\n\n'
                  '• معلومات الحساب: الاسم، البريد الإلكتروني، رقم الهاتف\n'
                  '• معلومات الملف الشخصي: الصورة الشخصية، الموقع، النبذة الشخصية\n'
                  '• بيانات الاستخدام: معلومات حول كيفية استخدامك للتطبيق\n'
                  '• بيانات النباتات: صور وتفاصيل النباتات التي تضيفها\n'
                  '• المعلومات التقنية: نوع الجهاز، إصدار نظام التشغيل، معرفات الجهاز',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'كيف نستخدم بياناتك',
              content: 'نستخدم بياناتك للأغراض التالية:\n\n'
                  '• توفير خدمات التطبيق وتحسينها\n'
                  '• إنشاء وإدارة حسابك\n'
                  '• التواصل معك بخصوص التحديثات والعروض\n'
                  '• تخصيص تجربتك في التطبيق\n'
                  '• تحليل استخدام التطبيق وتحسين أدائه',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'مشاركة البيانات',
              content: 'نحن لا نبيع بياناتك الشخصية لأطراف ثالثة. قد نشارك بياناتك في الحالات التالية:\n\n'
                  '• مع مقدمي الخدمات الذين يساعدوننا في تشغيل التطبيق\n'
                  '• عند الضرورة للامتثال للقانون أو حماية حقوقنا\n'
                  '• في حالة الاندماج أو الاستحواذ أو بيع الأصول',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'أمان البيانات',
              content: 'نحن نتخذ تدابير أمنية مناسبة لحماية بياناتك من الوصول غير المصرح به أو التغيير أو الإفصاح أو الإتلاف. نستخدم تقنيات التشفير وجدران الحماية وغيرها من الإجراءات الأمنية لحماية بياناتك.',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'حقوقك',
              content: 'لديك الحقوق التالية فيما يتعلق ببياناتك الشخصية:\n\n'
                  '• الوصول إلى بياناتك الشخصية\n'
                  '• تصحيح بياناتك غير الدقيقة\n'
                  '• حذف بياناتك\n'
                  '• الاعتراض على معالجة بياناتك\n'
                  '• سحب موافقتك في أي وقت',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'الاحتفاظ بالبيانات',
              content: 'نحتفظ ببياناتك الشخصية طالما كان ذلك ضروريًا لتوفير خدماتنا أو للامتثال للالتزامات القانونية. عند حذف حسابك، سنحذف بياناتك الشخصية أو نجعلها مجهولة المصدر.',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'التغييرات على سياسة الخصوصية',
              content: 'قد نقوم بتحديث سياسة الخصوصية هذه من وقت لآخر. سنخطرك بأي تغييرات جوهرية من خلال إشعار في التطبيق أو عبر البريد الإلكتروني.',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 16),
            _buildSection(
              context: context,
              title: 'اتصل بنا',
              content: 'إذا كانت لديك أي أسئلة أو مخاوف بشأن سياسة الخصوصية هذه أو ممارسات البيانات لدينا، يرجى التواصل معنا على privacy@greenland.com.',
              primaryColor: primaryColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            SizedBox(height: 24),
            Text(
              'آخر تحديث:20 مايو 2025',
              style: TextStyle(
                fontSize: 14,
                color: secondaryTextColor,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color primaryColor, Color cardColor, Color textColor, Color? secondaryTextColor) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.privacy_tip,
            color: primaryColor,
            size: 24,
          ),
          SizedBox(width: 16),
          Expanded(
            child: Text(
              'نحن نأخذ خصوصيتك على محمل الجد. يرجى قراءة سياسة الخصوصية هذه بعناية لفهم كيفية تعاملنا مع بياناتك الشخصية.',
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

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required String content,
    required Color primaryColor,
    required Color textColor,
    required Color? secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        SizedBox(height: 8),
        Text(
          content,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: secondaryTextColor,
          ),
        ),
      ],
    );
  }
}
