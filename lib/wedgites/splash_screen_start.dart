import 'package:flutter/material.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  
  @override
  void initState() {
    super.initState();
    
    // Create animation for fade-in effect
    _controller = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
    
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    
    _controller.forward();
    
    // Navigate to the appropriate screen after showing splash
    _checkAuthAndNavigate();
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  Future<void> _checkAuthAndNavigate() async {
    // Wait for animation to play
    await Future.delayed(const Duration(seconds: 3));
    
    if (!mounted) return;
    
    // Check if user has seen welcome page
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasSeenWelcome = prefs.getBool('has_seen_welcome') ?? false;
    
    // Determine which screen to show
    if (!hasSeenWelcome) {
      Navigator.pushReplacementNamed(context, '/welcome');
    } else {
      // Check if user is logged in
      User? currentUser = FirebaseAuth.instance.currentUser;
      
      if (currentUser != null) {
        Navigator.pushReplacementNamed(context, '/main');
      } else {
        bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;
        
        if (isLoggedIn) {
          Navigator.pushReplacementNamed(context, '/main');
        } else {
          Navigator.pushReplacementNamed(context, '/login');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Your plant loading animation
            PlantLoadingIndicator(
              width: 200,
              height: 200,
            ),
            
            // App name with fade-in animation
            FadeTransition(
              opacity: _animation,
              child: Padding(
                padding: const EdgeInsets.only(top: 32.0),
                child: Text(
                  'جرين لاند',  // Arabic for "Green Land"
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
            
            // Optional subtitle or tagline
            FadeTransition(
              opacity: _animation,
              child: Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  'معًا لمستقبل أكثر اخضرارًا',  // "Together for a greener future"
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white70 
                      : Colors.black54,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}