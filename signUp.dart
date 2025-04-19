import 'package:flutter/material.dart';
import 'package:green_land/color.dart';
import 'package:green_land/loginPage.dart';


class SignUp extends StatefulWidget {
  @override
  _SignUpState createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;
  bool _isSubmitting = false;
  late String _username;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorApp.backgroundColor, // Background color
      appBar: AppBar(
        backgroundColor: ColorApp.mainColor, // Main color for the AppBar
        title: Text(
          'إنشاء حساب',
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
                    'قم بالتسجيل للبدء!',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: ColorApp.mainColor, // Main color for the text
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20),
                  Text(
                    'أنشئ حسابك وابدأ الاستمتاع.',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 40),
                  _buildUsernameField(),
                  SizedBox(height: 16),
                  _buildEmailField(),
                  SizedBox(height: 16),
                  _buildPhoneNumberField(),
                  SizedBox(height: 16),
                  _buildPasswordField(),
                  SizedBox(height: 16),
                  _buildConfirmPasswordField(),
                  SizedBox(height: 24),
                  _buildSignUpButton(),
                  SizedBox(height: 16),
                  _buildAlreadyHaveAccountOption(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUsernameField() {
    return TextFormField(
      controller: _usernameController,
      decoration: InputDecoration(
        labelText: 'اسم المستخدم',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أدخل اسم المستخدم',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color for input field background
        prefixIcon: Icon(Icons.person, color: ColorApp.mainColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 15, horizontal: 10), // Adjusting padding for better alignment
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال اسم المستخدم';
        }
        return null;
      },
    );
  }

  Widget _buildEmailField() {
    return TextFormField(
      controller: _emailController,
      decoration: InputDecoration(
        labelText: 'البريد الإلكتروني',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أدخل البريد الإلكتروني',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color for input field background
        prefixIcon: Icon(Icons.email, color: ColorApp.mainColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 15, horizontal: 10), // Adjusting padding for better alignment
      ),
      validator: (value) {
        if (value == null || value.isEmpty || !RegExp(r'\S+@\S+\.\S+').hasMatch(value)) {
          return 'يرجى إدخال بريد إلكتروني صالح';
        }
        return null;
      },
    );
  }

  Widget _buildPhoneNumberField() {
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      decoration: InputDecoration(
        labelText: 'رقم الهاتف',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أدخل رقم الهاتف',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color for input field background
        prefixIcon: Icon(Icons.phone, color: ColorApp.mainColor),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 15, horizontal: 10), // Adjusting padding for better alignment
      ),
      validator: (value) {
        if (value == null || value.isEmpty || !RegExp(r'^\+?[1-9]\d{1,14}$').hasMatch(value)) {
          return 'يرجى إدخال رقم هاتف صالح';
        }
        return null;
      },
    );
  }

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
        fillColor: ColorApp.secondryColor, // Secondary color for input field background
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
        contentPadding: EdgeInsets.symmetric(vertical: 15, horizontal: 10), // Adjusting padding for better alignment
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى إدخال كلمة المرور';
        }
        return null;
      },
    );
  }

  Widget _buildConfirmPasswordField() {
    return TextFormField(
      controller: _confirmPasswordController,
      obscureText: _isConfirmPasswordHidden,
      decoration: InputDecoration(
        labelText: 'تأكيد كلمة المرور',
        labelStyle: TextStyle(color: ColorApp.mainColor),
        hintText: 'أعد إدخال كلمة المرور',
        hintStyle: TextStyle(color: ColorApp.mainColor.withOpacity(0.6)),
        filled: true,
        fillColor: ColorApp.secondryColor, // Secondary color for input field background
        prefixIcon: Icon(Icons.lock, color: ColorApp.mainColor),
        suffixIcon: IconButton(
          icon: Icon(
            _isConfirmPasswordHidden ? Icons.visibility : Icons.visibility_off,
            color: ColorApp.mainColor,
          ),
          onPressed: () {
            setState(() {
              _isConfirmPasswordHidden = !_isConfirmPasswordHidden;
            });
          },
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 15, horizontal: 10), // Adjusting padding for better alignment
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'يرجى تأكيد كلمة المرور';
        }
        if (value != _passwordController.text) {
          return 'كلمات المرور غير متطابقة';
        }
        return null;
      },
    );
  }

  Widget _buildSignUpButton() {
    return ElevatedButton(
      onPressed: _isSubmitting ? null : _handleSignUp,
      child: _isSubmitting
          ? CircularProgressIndicator(color: Colors.white)
          : Text(
              'إنشاء حساب',
              style: TextStyle(color: Colors.white,fontSize: 22, fontWeight: FontWeight.bold),
            ),
      style: ElevatedButton.styleFrom(
        backgroundColor: ColorApp.mainColor, // Main color for the sign-up button
        padding: EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: TextStyle(color: Colors.white),
        elevation: 6,
      ),
    );
  }

  Widget _buildAlreadyHaveAccountOption() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'هل لديك حساب بالفعل؟',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => LoginPage()), // Navigate back to LoginPage
            );
          },
          child: Text(
            'تسجيل الدخول',
            style: TextStyle(color: ColorApp.mainColor, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _handleSignUp() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSubmitting = true;
      });

      // Simulating sign-up delay
      await Future.delayed(Duration(seconds: 2));

      setState(() {
        _isSubmitting = false;
      });

      // Show success message or handle actual sign-up logic
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم التسجيل بنجاح! مرحبًا $_username')),
      );
    }
  }
}