import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({Key? key}) : super(key: key);

  @override
  _DeleteAccountPageState createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _formKey = GlobalKey<FormState>();
  
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  final _passwordController = TextEditingController();
  final _reasonController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _agreeToDelete = false;
  
  List<String> _deleteReasons = [
    'لم أعد بحاجة إلى التطبيق',
    'وجدت تطبيقًا أفضل',
    'التطبيق لا يلبي احتياجاتي',
    'أواجه مشاكل تقنية',
    'مخاوف تتعلق بالخصوصية',
    'سبب آخر',
  ];
  
  String? _selectedReason;

  @override
  void dispose() {
    _passwordController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    if (!_formKey.currentState!.validate() || !_agreeToDelete) {
      if (!_agreeToDelete) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('يرجى الموافقة على حذف الحساب')),
        );
      }
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      User? user = _auth.currentUser;
      
      if (user != null && user.email != null) {
        // Save feedback before deleting
        await _saveFeedback(user.uid);
        
        // Re-authenticate user
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: _passwordController.text,
        );
        
        await user.reauthenticateWithCredential(credential);
        
        // Delete user data from Firestore
        await _deleteUserData(user.uid);
        
        // Delete user account
        await user.delete();
        
        // Navigate to login screen
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'حدث خطأ أثناء حذف الحساب';
      
      if (e.code == 'wrong-password') {
        errorMessage = 'كلمة المرور غير صحيحة';
      } else if (e.code == 'requires-recent-login') {
        errorMessage = 'يرجى تسجيل الخروج وإعادة تسجيل الدخول ثم المحاولة مرة أخرى';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء حذف الحساب: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _saveFeedback(String userId) async {
    try {
      String reason = _selectedReason ?? '';
      if (_selectedReason == 'سبب آخر' && _reasonController.text.isNotEmpty) {
        reason = _reasonController.text;
      }
      
      await _firestore.collection('feedback').add({
        'userId': userId,
        'reason': reason,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error saving feedback: $e');
      // Continue with account deletion even if feedback saving fails
    }
  }

  Future<void> _deleteUserData(String userId) async {
    try {
      // Delete user document
      await _firestore.collection('users').doc(userId).delete();
      
      // Delete user settings
      final settingsCollection = _firestore.collection('users').doc(userId).collection('settings');
      final settingsDocs = await settingsCollection.get();
      for (var doc in settingsDocs.docs) {
        await doc.reference.delete();
      }
      
      // Delete user plants
      final plantsCollection = _firestore.collection('users').doc(userId).collection('plants');
      final plantsDocs = await plantsCollection.get();
      for (var doc in plantsDocs.docs) {
        await doc.reference.delete();
      }
      
      // Delete user reminders
      final remindersCollection = _firestore.collection('users').doc(userId).collection('reminders');
      final remindersDocs = await remindersCollection.get();
      for (var doc in remindersDocs.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      print('Error deleting user data: $e');
      // Continue with account deletion even if data deletion fails
    }
  }

  @override
  Widget build(BuildContext context) {
    // Theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color dangerColor = Colors.red;
    final Color backgroundColor = isDarkMode ? Colors.grey[900]! : Colors.white;
    final Color cardColor = isDarkMode ? Colors.grey[850]! : Colors.white;
    final Color textColor = isDarkMode ? Colors.white : Colors.black;
    final Color secondaryTextColor = isDarkMode ? Colors.white70 : Colors.grey[600]!;
    final Color inputFillColor = isDarkMode ? Colors.grey[800]! : Colors.grey[200]!;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: dangerColor,
        title: Text(
          'حذف الحساب',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: dangerColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildWarningCard(isDarkMode, dangerColor),
                    SizedBox(height: 24),
                    _buildSectionTitle('سبب حذف الحساب', dangerColor),
                    _buildReasonSelector(inputFillColor, secondaryTextColor, dangerColor, textColor),
                    if (_selectedReason == 'سبب آخر') ...[
                      SizedBox(height: 16),
                      _buildReasonField(inputFillColor, secondaryTextColor, textColor),
                    ],
                    SizedBox(height: 24),
                    _buildSectionTitle('تأكيد الهوية', dangerColor),
                    _buildPasswordField(inputFillColor, dangerColor, textColor),
                    SizedBox(height: 24),
                    _buildConfirmationCheckbox(dangerColor, textColor),
                    SizedBox(height: 30),
                    _buildDeleteButton(dangerColor),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildWarningCard(bool isDarkMode, Color dangerColor) {
    final lightShade = isDarkMode 
        ? HSLColor.fromColor(dangerColor).withLightness(0.15).toColor() 
        : HSLColor.fromColor(dangerColor).withLightness(0.95).toColor();
    final borderColor = isDarkMode 
        ? HSLColor.fromColor(dangerColor).withLightness(0.3).toColor() 
        : HSLColor.fromColor(dangerColor).withLightness(0.85).toColor();
    final textColor = isDarkMode 
        ? Colors.white 
        : HSLColor.fromColor(dangerColor).withLightness(0.4).toColor();
    
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: lightShade,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: dangerColor,
                size: 24,
              ),
              SizedBox(width: 16),
              Expanded(
                child: Text(
                  'تحذير: إجراء غير قابل للتراجع',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: dangerColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'حذف حسابك سيؤدي إلى إزالة جميع بياناتك بشكل دائم، بما في ذلك ملفك الشخصي، ونباتاتك، وإعداداتك، وتذكيراتك. لا يمكن التراجع عن هذا الإجراء.',
            style: TextStyle(
              fontSize: 14,
              color: textColor,
            ),
            textAlign: TextAlign.right,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color dangerColor) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: dangerColor,
        ),
      ),
    );
  }

  Widget _buildReasonSelector(Color inputFillColor, Color secondaryTextColor, Color dangerColor, Color textColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: inputFillColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          hint: Text(
            'اختر سببًا',
            style: TextStyle(color: secondaryTextColor),
          ),
          value: _selectedReason,
          items: _deleteReasons.map((reason) {
            return DropdownMenuItem<String>(
              value: reason,
              child: Text(
                reason,
                style: TextStyle(color: textColor),
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedReason = value;
            });
          },
          icon: Icon(Icons.arrow_drop_down, color: dangerColor),
          dropdownColor: inputFillColor,
        ),
      ),
    );
  }

  Widget _buildReasonField(Color inputFillColor, Color secondaryTextColor, Color textColor) {
    return TextFormField(
      controller: _reasonController,
      maxLines: 3,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        hintText: 'يرجى ذكر سبب حذف الحساب',
        hintStyle: TextStyle(color: secondaryTextColor),
        filled: true,
        fillColor: inputFillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.all(16),
      ),
    );
  }

  Widget _buildPasswordField(Color inputFillColor, Color dangerColor, Color textColor) {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        labelText: 'كلمة المرور',
        labelStyle: TextStyle(color: dangerColor),
        hintText: 'أدخل كلمة المرور الحالية',
        hintStyle: TextStyle(color: dangerColor.withOpacity(0.6)),
        filled: true,
        fillColor: inputFillColor,
        prefixIcon: Icon(Icons.lock_outline, color: dangerColor),
        suffixIcon: IconButton(
          icon: Icon(
            _obscurePassword ? Icons.visibility_off : Icons.visibility,
            color: dangerColor,
          ),
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال كلمة المرور';
        }
        return null;
      },
    );
  }

  Widget _buildConfirmationCheckbox(Color dangerColor, Color textColor) {
    return CheckboxListTile(
      title: Text(
        'أوافق على حذف حسابي وجميع بياناتي بشكل دائم',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      value: _agreeToDelete,
      onChanged: (value) {
        setState(() {
          _agreeToDelete = value ?? false;
        });
      },
      activeColor: dangerColor,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
    );
  }

  Widget _buildDeleteButton(Color dangerColor) {
    return Container(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _deleteAccount,
        child: Text(
          'حذف الحساب',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: dangerColor,
          padding: EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 6,
        ),
      ),
    );
  }
}
