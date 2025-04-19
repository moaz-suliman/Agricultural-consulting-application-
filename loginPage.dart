import 'package:flutter/material.dart';
import 'package:green_land/mainPage.dart'; // Navigate to MainPage after successful login
import 'package:green_land/color.dart'; // Color configuration
import 'package:green_land/resetPassword.dart'; // Forgot password page
import 'package:green_land/signUp.dart'; // Sign Up page

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorApp.backgroundColor, // Background color
      appBar: AppBar(
        backgroundColor: ColorApp.mainColor, // Main color for the AppBar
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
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
                  // Add the eco icon
                  Icon(
                    Icons.eco_rounded,
                    color: ColorApp.mainColor, // Main color for the icon
                    size: 150, // Icon size
                  ),
                  SizedBox(height: 40),
                  Text(
                    'مرحبًا بعودتك!',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: ColorApp.mainColor, // Main color for the text
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20),
                  Text(
                    'قم بتسجيل الدخول لحسابك للبدء.',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 40),
                  _buildUsernameField(),
                  SizedBox(height: 16),
                  _buildPasswordField(),
                  SizedBox(height: 24),
                  _buildLoginButton(),
                  SizedBox(height: 16),
                  _buildForgotPasswordButton(), // Forgot Password link
                  SizedBox(height: 40),
                  _buildSignUpOption(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Username input field
  Widget _buildUsernameField() {
    return TextFormField(
      controller: _usernameController,
      decoration: InputDecoration(
        labelText: 'اسم المستخدم',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أدخل اسم المستخدم',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color usage
        prefixIcon: Icon(Icons.person, color: ColorApp.mainColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال اسم المستخدم';
        }
        return null;
      },
      autofocus: true, // This will make the field focus when the page loads
    );
  }

  // Password input field
  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _isPasswordHidden,
      decoration: InputDecoration(
        labelText: 'كلمة المرور',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أدخل كلمة المرور',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color usage
        prefixIcon: Icon(Icons.lock, color: ColorApp.mainColor),
        suffixIcon: IconButton(
          icon: Icon(
            _isPasswordHidden ? Icons.visibility : Icons.visibility_off,
            color: ColorApp.mainColor,
          ),
          onPressed: () {
            setState(() {
              _isPasswordHidden = !_isPasswordHidden;
            });
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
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

  // Login button
  Widget _buildLoginButton() {
    return ElevatedButton(
      onPressed: _isSubmitting ? null : _handleLogin,
      child: _isSubmitting
          ? CircularProgressIndicator(color: Colors.white)
          : Text(
              'تسجيل الدخول',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white), // Set text color to white
            ),
      style: ElevatedButton.styleFrom(
        backgroundColor: ColorApp.mainColor, // Main color for the login button
        padding: EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: TextStyle(color: Colors.white),
        elevation: 6,
      ),
    );
  }

  // Forgot password button
  Widget _buildForgotPasswordButton() {
    return TextButton(
      onPressed: () {
        // Navigate to the ForgotPasswordPage
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => ForgotPasswordPage()),
        );
      },
      child: Text(
        'هل نسيت كلمة المرور؟',
        style: TextStyle(color: ColorApp.mainColor, fontWeight: FontWeight.bold),
      ),
    );
  }

  // Sign up option button
  Widget _buildSignUpOption() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ليس لديك حساب؟',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => SignUp()), // Navigate to sign-up page
            );
          },
          child: Text(
            'إنشاء حساب',
            style: TextStyle(color: ColorApp.mainColor, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  // Handle login logic
  void _handleLogin() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSubmitting = true;
      });

      // Simulating login delay
      await Future.delayed(Duration(seconds: 2));

      setState(() {
        _isSubmitting = false;
      });

      // Check if username and password are correct
      String username = _usernameController.text;
      String password = _passwordController.text;

      // For now, assume the login is successful if both are non-empty
      // You can replace this with actual authentication logic
      if (username == '1' && password == '1') {
        // Navigate to MainPage after login, passing the username
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => MainPage(username: username)), // Pass the username here
        );

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تسجيل الدخول بنجاح! مرحبًا $username')),
        );
      } else {
        // Show error message for incorrect credentials
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('اسم المستخدم أو كلمة المرور غير صحيحة')),
        );
      }
    }
  }
}