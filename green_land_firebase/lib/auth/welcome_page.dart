import 'package:flutter/material.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:green_land_firebase/auth/sign_up._page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({Key? key}) : super(key: key);

  @override
  _WelcomePageState createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  int _currentPage = 0;
  
  // Use const list of pages for memory efficiency and performance
  static const List<Map<String, dynamic>> _pages = [
    {
      'title': 'مرحبًا بك في Green Land',
      'description': 'منصة للتواصل والتعلم حول الزراعة والبيئة',
      'icon': Icons.eco,
      'color': Colors.green,
    },
    {
      'title': 'تواصل مع المزارعين والخبراء',
      'description': 'شارك تجاربك واستفد من خبرات الآخرين في مجال الزراعة',
      'icon': Icons.people,
      'color': Colors.blue,
    },
    {
      'title': 'احصل على استشارات زراعية',
      'description': 'تواصل مع خبراء متخصصين للحصول على استشارات في مجال الزراعة',
      'icon': Icons.question_answer,
      'color': Colors.orange,
    },
  ];

  @override
  void initState() {
    super.initState();
    
    // Optimize animation controller with shorter duration
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400), // Reduced from 600ms
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
      ),
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
      ),
    );
    
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      setState(() {
        _currentPage++;
      });
      _animationController.reset();
      _animationController.forward();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      setState(() {
        _currentPage--;
      });
      _animationController.reset();
      _animationController.forward();
    }
  }

  // Save welcome seen status using async/await pattern for better error handling
  Future<void> _saveWelcomeSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_seen_welcome', true);
    } catch (e) {
      debugPrint('Error saving welcome status: $e');
      // Still continue with navigation even if save fails
    }
  }

  void _navigateToLogin() async {
    await _saveWelcomeSeen();
    
    if (!mounted) return;
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  void _navigateToSignUp() async {
    await _saveWelcomeSeen();
    
    if (!mounted) return;
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const SignUpPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextButton(
                  onPressed: _navigateToLogin,
                  child: Text(
                    'تخطي',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
            
            // Page indicator - optimized with AnimatedContainer
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == index ? 20 : 10,
                    height: 10,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: _currentPage == index
                          ? primaryColor
                          : primaryColor.withOpacity(0.3),
                    ),
                  ),
                ),
              ),
            ),
            
            // Content - optimized with cached values
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Icon with cached color value for better performance
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            color: _pages[_currentPage]['color'].withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _pages[_currentPage]['icon'],
                            size: 120,
                            color: _pages[_currentPage]['color'],
                          ),
                        ),
                        const SizedBox(height: 40),
                        
                        // Title - use const for SizedBox
                        Text(
                          _pages[_currentPage]['title'],
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        
                        // Description
                        Text(
                          _pages[_currentPage]['description'],
                          style: TextStyle(
                            fontSize: 16,
                            color: secondaryTextColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            
            // Navigation buttons
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back button - use const for SizedBox
                  _currentPage > 0
                      ? TextButton.icon(
                          onPressed: _previousPage,
                          icon: const Icon(Icons.arrow_back_ios, size: 16),
                          label: const Text('السابق'),
                          style: TextButton.styleFrom(
                            foregroundColor: primaryColor,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        )
                      : const SizedBox(width: 100), // Empty space for alignment
                  
                  // Next button - only show when not on last page
                  _currentPage < _pages.length - 1
                      ? ElevatedButton.icon(
                          onPressed: _nextPage,
                          icon: const Text('التالي'),
                          label: const Icon(Icons.arrow_forward_ios, size: 16),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        )
                      : const SizedBox(width: 100), // Empty space for alignment when on last page
                ],
              ),
            ),
            
            // Login and Sign Up buttons (only on last page) - optimized with conditional rendering
            if (_currentPage == _pages.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 32.0),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _navigateToLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'تسجيل الدخول',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _navigateToSignUp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey,
                          foregroundColor: Colors.black87,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'إنشاء حساب جديد',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}