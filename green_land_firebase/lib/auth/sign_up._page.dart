import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:convert';


class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  _SignUpPageState createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;
  bool _isSubmitting = false;
  bool _isGoogleSigningUp = false;
  String? _selectedRole = 'farmer'; // Changed default from 'user' to 'farmer'
  
  // Degree image for agricultural engineers (now optional)
  File? _degreeImage;
  String _degreeFileName = '';
  String? _degreeImageUrl;
  
  // Profile picture for all users (now optional)
  File? _profileImage;
  String _profileFileName = '';
  String? _profileImageUrl;
  
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final ImagePicker _picker = ImagePicker();
  
  // ImgBB API key
  final String _imgbbApiKey = 'b2bd3e6640345175405d92f6162ef07c';

  @override
  void initState() {
    super.initState();
    // Add listener to update profile preview when username changes
    _usernameController.addListener(() {
      if (_profileImage == null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Function to convert English role to Arabic for userType
  String _getUserTypeInArabic(String role) {
    switch (role) {
      case 'farmer':
        return 'مزارع';
      case 'agricultural_engineer':
        return 'مهندس زراعي';
      default:
        return role;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final accentColor = Colors.teal; // Secondary color for additional elements
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[50]; // Lighter background
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final dividerColor = isDarkMode ? Colors.grey[700] : Colors.grey[200];
    
    // Use the theme from context for consistency
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        centerTitle: true,
        title: Text(
          'إنشاء حساب',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 22,
          ),
        ),
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              primaryColor.withOpacity(0.1),
              backgroundColor!,
              backgroundColor,
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: SingleChildScrollView(
              child: AnimatedContainer(
                duration: Duration(milliseconds: 500),
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: isDarkMode 
                          ? Colors.black.withOpacity(0.3) 
                          : Colors.black.withOpacity(0.1),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: 10),
                      // Logo or App Icon
                      Container(
                        padding: EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.eco_rounded,
                          color: primaryColor,
                          size: 60,
                        ),
                      ),
                      SizedBox(height: 20),
                      Text(
                        'انضم إلينا اليوم!',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'سجل حسابك للوصول إلى الاستشارات الزراعية',
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryTextColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 25),
                      
                      // Profile picture upload (now optional)
                      _buildProfileImagePicker(primaryColor, cardColor!, textColor, secondaryTextColor),
                      SizedBox(height: 25),
                      
                      // Role selection
                      _buildRoleSelection(primaryColor, textColor, accentColor),
                      SizedBox(height: 25),
                      
                      // Form fields
                      _buildUsernameField(primaryColor, cardColor),
                      SizedBox(height: 16),
                      _buildEmailField(primaryColor, cardColor),
                      SizedBox(height: 16),
                      _buildPasswordField(primaryColor, cardColor),
                      SizedBox(height: 16),
                      _buildConfirmPasswordField(primaryColor, cardColor),
                      
                      // Conditional field for agricultural engineers (now optional)
                      if (_selectedRole == 'agricultural_engineer') ...[
                        SizedBox(height: 20),
                        _buildDegreeUploadField(primaryColor, cardColor, textColor, secondaryTextColor),
                      ],
                      
                      SizedBox(height: 30),
                      _buildSignUpButton(primaryColor),
                      SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: Divider(color: dividerColor)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'أو',
                              style: TextStyle(color: secondaryTextColor),
                            ),
                          ),
                          Expanded(child: Divider(color: dividerColor)),
                        ],
                      ),
                      SizedBox(height: 16),
                      _buildGoogleSignUpButton(primaryColor, cardColor, textColor, secondaryTextColor),
                      SizedBox(height: 16),
                      _buildLoginButton(primaryColor, textColor),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileImagePicker(Color primaryColor, Color cardColor, Color textColor, Color? secondaryTextColor) {
    return Column(
      children: [
        GestureDetector(
          onTap: _pickProfileImage,
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primaryColor.withOpacity(0.5),
                    width: 2,
                  ),
                  image: _profileImage != null
                      ? DecorationImage(
                          image: FileImage(_profileImage!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _profileImage == null
                    ? Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            _usernameController.text.isNotEmpty 
                                ? _usernameController.text[0].toUpperCase()
                                : '؟',
                            style: TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      )
                    : null,
              ),
              Container(
                padding: EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: primaryColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: cardColor,
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.camera_alt,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10),
        Text(
          _profileImage == null ? 'أضف صورة شخصية (اختياري)' : 'تم اختيار الصورة',
          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Future<void> _pickProfileImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    
    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
        _profileFileName = pickedFile.name;
      });
    }
  }

  Widget _buildRoleSelection(Color primaryColor, Color textColor, Color accentColor) {
    return Column(
      children: [
        Text(
          'اختر دورك:',
          style: TextStyle(
            fontSize: 18, 
            fontWeight: FontWeight.bold, 
            color: primaryColor,
          ),
        ),
        SizedBox(height: 15),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildCustomRadioButton('مزارع', 'farmer', primaryColor, textColor),
            SizedBox(width: 20),
            _buildCustomRadioButton('مهندس زراعي', 'agricultural_engineer', accentColor, textColor),
          ],
        ),
      ],
    );
  }

  Widget _buildCustomRadioButton(String label, String value, Color buttonColor, Color textColor) {
    final isSelected = _selectedRole == value;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedRole = value;
        });
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        decoration: BoxDecoration(
          color: isSelected ? buttonColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? buttonColor : buttonColor.withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: buttonColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  )
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : textColor,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildDegreeUploadField(Color primaryColor, Color cardColor, Color textColor, Color? secondaryTextColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'قم بتحميل شهادتك (اختياري):',
          style: TextStyle(
            fontSize: 16, 
            fontWeight: FontWeight.bold, 
            color: primaryColor,
          ),
        ),
        SizedBox(height: 12),
        GestureDetector(
          onTap: _pickDegreeImage,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: primaryColor.withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.upload_file,
                  color: primaryColor,
                ),
                SizedBox(width: 10),
                Text(
                  'اختيار ملف الشهادة',
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_degreeImage != null) ...[
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: primaryColor.withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Colors.green,
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تم اختيار: $_degreeFileName',
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: Colors.red,
                    size: 20,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(),
                  onPressed: () {
                    setState(() {
                      _degreeImage = null;
                      _degreeFileName = '';
                      _degreeImageUrl = null;
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickDegreeImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    
    if (pickedFile != null) {
      setState(() {
        _degreeImage = File(pickedFile.path);
        _degreeFileName = pickedFile.name;
      });
    }
  }

  Widget _buildUsernameField(Color primaryColor, Color cardColor) {
    return TextFormField(
      controller: _usernameController,
      decoration: InputDecoration(
        labelText: 'اسم المستخدم',
        labelStyle: TextStyle(color: primaryColor),
        hintText: 'أدخل اسم المستخدم',
        hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
        filled: true,
        fillColor: cardColor,
        prefixIcon: Icon(Icons.person, color: primaryColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال اسم المستخدم';
        }
        return null;
      },
    );
  }

  Widget _buildEmailField(Color primaryColor, Color cardColor) {
    return TextFormField(
      controller: _emailController,
      decoration: InputDecoration(
        labelText: 'البريد الإلكتروني',
        labelStyle: TextStyle(color: primaryColor),
        hintText: 'أدخل البريد الإلكتروني',
        hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
        filled: true,
        fillColor: cardColor,
        prefixIcon: Icon(Icons.email, color: primaryColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال البريد الإلكتروني';
        }
        if (!RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(value)) {
          return 'يرجى إدخال بريد إلكتروني صالح';
        }
        return null;
      },
    );
  }

  Widget _buildPasswordField(Color primaryColor, Color cardColor) {
    return TextFormField(
      controller: _passwordController,
      obscureText: _isPasswordHidden,
      decoration: InputDecoration(
        labelText: 'كلمة المرور',
        labelStyle: TextStyle(color: primaryColor),
        hintText: 'أدخل كلمة المرور',
        hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
        filled: true,
        fillColor: cardColor,
        prefixIcon: Icon(Icons.lock, color: primaryColor),
        suffixIcon: IconButton(
          icon: Icon(
            _isPasswordHidden ? Icons.visibility : Icons.visibility_off,
            color: primaryColor,
          ),
          onPressed: () {
            setState(() {
              _isPasswordHidden = !_isPasswordHidden;
            });
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال كلمة المرور';
        }
        if (value.length < 6) {
          return 'يجب أن تكون كلمة المرور 6 أحرف على الأقل';
        }
        return null;
      },
    );
  }

  Widget _buildConfirmPasswordField(Color primaryColor, Color cardColor) {
    return TextFormField(
      controller: _confirmPasswordController,
      obscureText: _isConfirmPasswordHidden,
      decoration: InputDecoration(
        labelText: 'تأكيد كلمة المرور',
        labelStyle: TextStyle(color: primaryColor),
        hintText: 'أعد إدخال كلمة المرور',
        hintStyle: TextStyle(color: primaryColor.withOpacity(0.6)),
        filled: true,
        fillColor: cardColor,
        prefixIcon: Icon(Icons.lock, color: primaryColor),
        suffixIcon: IconButton(
          icon: Icon(
            _isConfirmPasswordHidden ? Icons.visibility : Icons.visibility_off,
            color: primaryColor,
          ),
          onPressed: () {
            setState(() {
              _isConfirmPasswordHidden = !_isConfirmPasswordHidden;
            });
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال تأكيد كلمة المرور';
        }
        if (value != _passwordController.text) {
          return 'كلمة المرور غير متطابقة';
        }
        return null;
      },
    );
  }

  Widget _buildSignUpButton(Color primaryColor) {
    return Container(
      width: double.infinity,
      height: 55,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryColor, Colors.teal],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.5),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _handleSignUp,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
        child: _isSubmitting
            ? SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                'إنشاء حساب',
                style: TextStyle(
                  fontSize: 18, 
                  fontWeight: FontWeight.bold, 
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildGoogleSignUpButton(Color primaryColor, Color cardColor, Color textColor, Color? secondaryTextColor) {
    return Container(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isGoogleSigningUp ? null : _handleGoogleSignUp,
        icon: _isGoogleSigningUp 
             ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: textColor,
                  strokeWidth: 2,
                ),
              )
            : FaIcon(FontAwesomeIcons.google, color: Colors.red),
        label: Text(
          'التسجيل باستخدام Google',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: cardColor,
          padding: EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: Colors.grey.withOpacity(0.3)),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Widget _buildLoginButton(Color primaryColor, Color textColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'لديك حساب بالفعل؟',
          style: TextStyle(color: textColor),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Text(
            'تسجيل الدخول',
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  // Upload image to ImgBB
  Future<String?> _uploadImageToImgBB(File imageFile) async {
    try {
      final uri = Uri.parse('https://api.imgbb.com/1/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['key'] = _imgbbApiKey
        ..files.add(await http.MultipartFile.fromPath('image', imageFile.path));
      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final jsonData = json.decode(responseData);
      if (response.statusCode == 200 && jsonData['success'] == true) {
        return jsonData['data']['url'];
      } else {
        print('Failed to upload image: ${jsonData['error']['message']}');
        return null;
      }
    } catch (e) {
      print('Error uploading image: $e');
      return null;
    }
  }

  // Modified _handleSignUp method with proper navigation
  void _handleSignUp() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSubmitting = true;
      });
      
      try {
        // Upload profile image if provided (now optional)
        String? profileImageUrl;
        if (_profileImage != null) {
          profileImageUrl = await _uploadImageToImgBB(_profileImage!);
          
          if (profileImageUrl == null) {
            setState(() {
              _isSubmitting = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('فشل تحميل الصورة الشخصية، يرجى المحاولة مرة أخرى'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
        
        // Upload degree image if provided (now optional)
        String? degreeImageUrl;
        if (_selectedRole == 'agricultural_engineer' && _degreeImage != null) {
          degreeImageUrl = await _uploadImageToImgBB(_degreeImage!);
          if (degreeImageUrl == null) {
            setState(() {
              _isSubmitting = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('فشل تحميل صورة الشهادة، يرجى المحاولة مرة أخرى'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }
        
        // Create user with email and password
        UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );
        
        // Store user data in Firestore
        Map<String, dynamic> userData = {
          'username': _usernameController.text,
          'email': _emailController.text,
          'userType': _getUserTypeInArabic(_selectedRole!), // Convert to Arabic
          'createdAt': FieldValue.serverTimestamp(),
          'lastLogin': FieldValue.serverTimestamp(),
          'displayName': _usernameController.text,
          'role': _selectedRole, // Keep in English
          'uid': userCredential.user?.uid,
        };
        
        // Only add profile image URL if it exists
        if (profileImageUrl != null) {
          userData['profileImageUrl'] = profileImageUrl;
        }
        
        // Add degree image URL if agricultural engineer role is selected and image was uploaded
        if (_selectedRole == 'agricultural_engineer') {
          if (degreeImageUrl != null) {
            userData['degreeImageUrl'] = degreeImageUrl;
            userData['isVerified'] = false; // Needs admin approval
          } else {
            // No degree uploaded, but user is agricultural engineer
            userData['isVerified'] = false; // Still needs admin approval
          }
        }
        
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user?.uid).set(userData);
        
        // Update display name in Firebase Auth
        await userCredential.user?.updateDisplayName(_usernameController.text);
        
        // Only update profile photo URL if image was uploaded
        if (profileImageUrl != null) {
          await userCredential.user?.updatePhotoURL(profileImageUrl);
        }
        
        setState(() {
          _isSubmitting = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إنشاء الحساب بنجاح! مرحبًا ${_usernameController.text}'),
            backgroundColor: Theme.of(context).primaryColor,
          ),
        );
        
        // UPDATED NAVIGATION: Instead of just popping back, we navigate to the login page
        // and clear the navigation stack
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => LoginPage()),
          (route) => false, // Removes all previous routes
        );
        
      } on FirebaseAuthException catch (e) {
        setState(() {
          _isSubmitting = false;
        });
        
        String errorMessage;
        if (e.code == 'weak-password') {
          errorMessage = 'كلمة المرور ضعيفة جدًا';
        } else if (e.code == 'email-already-in-use') {
          errorMessage = 'البريد الإلكتروني مستخدم بالفعل';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'البريد الإلكتروني غير صالح';
        } else {
          errorMessage = 'حدث خطأ: ${e.message}';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      } catch (e) {
        setState(() {
          _isSubmitting = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل إنشاء الحساب: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Updated Google Sign Up Method with proper navigation
  Future<void> _handleGoogleSignUp() async {
    setState(() {
      _isGoogleSigningUp = true;
    });
    try {
      // Show role selection dialog for Google sign-up
      final selectedRole = await _showRoleSelectionDialog();
      
      if (selectedRole == null) {
        setState(() {
          _isGoogleSigningUp = false;
        });
        return;
      }
      
      // Begin Google sign-in process
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      
      if (googleUser == null) {
        setState(() {
          _isGoogleSigningUp = false;
        });
        return;
      }
      
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      
      // Sign in with Google credential
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;
      
      if (user != null) {
        // Check if user already exists in Firestore
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        
        if (!userDoc.exists) {
          // If user doesn't exist, create a new document
          Map<String, dynamic> newUserData = {
            'username': user.displayName ?? user.email?.split('@')[0] ?? 'User',
            'email': user.email,
            'userType': _getUserTypeInArabic(selectedRole), // Convert to Arabic
            'createdAt': FieldValue.serverTimestamp(),
            'lastLogin': FieldValue.serverTimestamp(),
            'signInMethod': 'google',
            'displayName': user.displayName ?? user.email?.split('@')[0] ?? 'User',
            'role': selectedRole, // Keep in English
            'uid': user.uid,
          };
          
          // Add Google profile photo if available
          if (user.photoURL != null) {
            newUserData['profileImageUrl'] = user.photoURL;
          }
          
          // If agricultural engineer, set verification status
          if (selectedRole == 'agricultural_engineer') {
            newUserData['isVerified'] = false; // Needs admin approval even without degree
          }
          
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set(newUserData);
        } else {
          // Update last login time and role
          await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
            'lastLogin': FieldValue.serverTimestamp(),
            'userType': _getUserTypeInArabic(selectedRole), // Convert to Arabic
            'role': selectedRole, // Keep in English
          });
        }
        
        setState(() {
          _isGoogleSigningUp = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تسجيل الدخول بنجاح! مرحبًا ${user.displayName}'),
            backgroundColor: Theme.of(context).primaryColor,
          ),
        );
        
        // UPDATED NAVIGATION: Instead of just popping, navigate to the login page
        // and clear the navigation stack
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => LoginPage()),
          (route) => false, // Removes all previous routes
        );
      }
    } catch (e) {
      setState(() {
        _isGoogleSigningUp = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل التسجيل باستخدام Google: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<String?> _showRoleSelectionDialog() async {
    final primaryColor = Theme.of(context).primaryColor;
    final accentColor = Colors.teal;
    
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.grey[850] : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'اختر دورك',
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 22,
            ),
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'يرجى اختيار دورك في التطبيق:',
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodyMedium?.color,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 25),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildRoleDialogButton(context, 'مزارع', 'farmer', primaryColor),
                  _buildRoleDialogButton(context, 'مهندس زراعي', 'agricultural_engineer', accentColor),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleDialogButton(BuildContext context, String label, String value, Color buttonColor) {
    return ElevatedButton(
      onPressed: () {
        Navigator.of(context).pop(value);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: buttonColor,
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        elevation: 4,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }
}