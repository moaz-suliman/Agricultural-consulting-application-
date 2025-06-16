import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/main_page.dart';
import 'package:green_land_firebase/admin_pages/admin_panel.dart';
import 'package:green_land_firebase/auth/reset_password.dart';
import 'package:green_land_firebase/auth/sign_up._page.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordHidden = true;
  bool _isSubmitting = false;
  bool _isGoogleSigningIn = false;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Admin emails for testing (you can modify this list)
  final List<String> _adminEmails = [
    'admin@greenland.com',
    'admin@example.com',
    // Add your email here for testing
    // 'your_email@gmail.com',
  ];

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_cleanEmailWhitespace);
  }

  @override
  void dispose() {
    _emailController.removeListener(_cleanEmailWhitespace);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _cleanEmailWhitespace() {
    final text = _emailController.text;
    final trimmedText = text.trim();
    
    if (text != trimmedText) {
      _emailController.text = trimmedText;
      _emailController.selection = TextSelection.fromPosition(
        TextPosition(offset: trimmedText.length),
      );
    }
  }

  // Check if user is admin - multiple methods for flexibility
  Future<bool> _isUserAdmin(User user) async {
    // Method 1: Check by email (for quick testing)
    if (_adminEmails.contains(user.email?.toLowerCase())) {
      return true;
    }
    
    // Method 2: Check Firestore user document
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      if (userDoc.exists) {
        final userData = userDoc.data()!;
        
        // Check if user has admin flag
        if (userData['isAdmin'] == true) {
          return true;
        }
        
        // Check if userType is admin
        if (userData['userType'] == 'admin') {
          return true;
        }
      }
    } catch (e) {
      debugPrint('Error checking admin status: $e');
    }
    
    return false;
  }

  // Handle successful login with admin check
  Future<void> _handleSuccessfulLogin(User user, {bool isGoogleSignIn = false}) async {
    try {
      // Save login state
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_logged_in', true);
      await prefs.setString('user_email', user.email?.trim() ?? '');
      
      // Check if user is admin
      final isAdmin = await _isUserAdmin(user);
      
      if (isAdmin) {
        // Navigate to admin panel
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const AdvancedAdminPanel(),
          ),
        );
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('مرحبًا بك في لوحة التحكم الإدارية!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        // Navigate to regular app
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainPage(
              username: isGoogleSignIn 
                  ? (user.displayName ?? user.email?.trim() ?? '')
                  : user.email?.trim() ?? '',
              userType: '',
            ),
          ),
        );
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تسجيل الدخول بنجاح! مرحبًا ${isGoogleSignIn ? user.displayName : user.email}'),
            backgroundColor: Theme.of(context).primaryColor,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error in _handleSuccessfulLogin: $e');
      
      // Fallback: navigate to regular app
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => MainPage(
            username: user.email?.trim() ?? '',
            userType: '',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryColor = theme.primaryColor;
    final backgroundColor = theme.scaffoldBackgroundColor;
    final cardColor = theme.cardColor;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        centerTitle: true,
        title: Text(
          'تسجيل الدخول',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: AnimatedContainer(
            duration: Duration(milliseconds: 500),
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: isDarkMode
                      ? Colors.black.withOpacity(0.3)
                      : Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: ListView(
                shrinkWrap: true,
                children: [
                  SizedBox(height: 40),
                  Icon(
                    Icons.eco_rounded,
                    color: primaryColor,
                    size: 150,
                  ),
                  SizedBox(height: 40),
                  Text(
                    'مرحبًا بعودتك!',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20),
                  Text(
                    'قم بتسجيل الدخول لحسابك للبدء.',
                    style: TextStyle(
                      fontSize: 16,
                      color: secondaryTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  
                  // Admin testing info (you can remove this later)
                  if (_adminEmails.isNotEmpty)
                    Container(
                      margin: EdgeInsets.only(top: 20),
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: primaryColor.withOpacity(0.3)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.admin_panel_settings, 
                                   color: primaryColor, size: 16),
                              SizedBox(width: 8),
                              Text(
                                'وضع الاختبار - المشرفين:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Text(
                            _adminEmails.join(', '),
                            style: TextStyle(
                              fontSize: 11,
                              color: primaryColor.withOpacity(0.8),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  
                  SizedBox(height: 40),
                  _buildEmailField(primaryColor, cardColor),
                  SizedBox(height: 16),
                  _buildPasswordField(primaryColor, cardColor),
                  SizedBox(height: 24),
                  _buildLoginButton(primaryColor, colorScheme.onPrimary),
                  SizedBox(height: 16),
                  _buildGoogleSignInButton(primaryColor, cardColor, textColor),
                  SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildForgotPasswordButton(primaryColor),
                      Text(' | ', style: TextStyle(color: theme.dividerColor)),
                      _buildSignUpButton(primaryColor),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailField(Color primaryColor, Color cardColor) {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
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
        final trimmedEmail = value.trim();
        if (!RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(trimmedEmail)) {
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
        return null;
      },
    );
  }

  Widget _buildLoginButton(Color primaryColor, Color onPrimaryColor) {
    return ElevatedButton(
      onPressed: _isSubmitting ? null : _handleLogin,
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        padding: EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 6,
      ),
      child: _isSubmitting
          ? SizedBox(
              height: 20,
              width: 20,
              child: PlantLoadingIndicator(),
            )
          : Text(
              'تسجيل الدخول',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: onPrimaryColor,
              ),
            ),
    );
  }

  Widget _buildGoogleSignInButton(Color primaryColor, Color cardColor, Color textColor) {
    return ElevatedButton.icon(
      onPressed: _isGoogleSigningIn ? null : _handleGoogleSignIn,
      icon: _isGoogleSigningIn
          ? SizedBox(
              height: 20,
              width: 20,
              child: PlantLoadingIndicator(),
            )
          : FaIcon(FontAwesomeIcons.google, color: textColor),
      label: Text(
        'تسجيل الدخول باستخدام Google',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: cardColor,
        padding: EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: primaryColor.withOpacity(0.3)),
        ),
        elevation: 2,
      ),
    );
  }

  Widget _buildForgotPasswordButton(Color primaryColor) {
    return TextButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ForgotPasswordPage()),
        );
      },
      child: Text(
        'نسيت كلمة المرور؟',
        style: TextStyle(
          color: primaryColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSignUpButton(Color primaryColor) {
    return TextButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => SignUpPage()),
        );
      },
      child: Text(
        'إنشاء حساب جديد',
        style: TextStyle(
          color: primaryColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _handleLogin() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSubmitting = true;
      });
      
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      
      try {
        UserCredential userCredential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        
        setState(() {
          _isSubmitting = false;
        });
        
        // Handle successful login with admin check
        await _handleSuccessfulLogin(userCredential.user!);
        
      } on FirebaseAuthException catch (e) {
        setState(() {
          _isSubmitting = false;
        });
        String errorMessage;
        
        if (e.code == 'user-not-found') {
          errorMessage = 'البريد الإلكتروني غير مسجل في النظام';
        } else if (e.code == 'wrong-password') {
          errorMessage = 'كلمة المرور غير صحيحة';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'البريد الإلكتروني غير صالح';
        } else {
          errorMessage = 'حدث خطأ غير معروف: ${e.message}';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isGoogleSigningIn = true;
    });
    
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      
      if (googleUser == null) {
        setState(() {
          _isGoogleSigningIn = false;
        });
        return;
      }
      
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;
      
      setState(() {
        _isGoogleSigningIn = false;
      });
      
      if (user != null) {
        // Handle successful login with admin check
        await _handleSuccessfulLogin(user, isGoogleSignIn: true);
      }
    } catch (e) {
      setState(() {
        _isGoogleSigningIn = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل تسجيل الدخول باستخدام Google: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}