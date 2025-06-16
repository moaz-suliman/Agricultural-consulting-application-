import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:green_land_firebase/ab_main_page_things/screens/main_page.dart';
import 'package:green_land_firebase/auth/welcome_page.dart';
import 'package:green_land_firebase/message_and_chat/chat_window.dart';
import 'package:green_land_firebase/providers/notification_provider.dart';
import 'package:green_land_firebase/screens/notifications_screen.dart';
import 'package:green_land_firebase/services/deep_link_service.dart';
import 'package:green_land_firebase/services/notification_service.dart';
import 'package:green_land_firebase/test_files/notification_test_screen.dart';
import 'package:green_land_firebase/user_profile_things/screens/user_profile_page.dart';
import 'package:green_land_firebase/user_status_manager.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:green_land_firebase/wedgites/restart_wedgit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:green_land_firebase/auth/login_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';

// Theme settings provider
class UserSettingsProvider with ChangeNotifier {
  String _themeMode = 'system';
  String _accentColor = 'green';
  bool _isLoaded = false;
  bool _isLoading = false;

  String get themeMode => _themeMode;
  String get accentColor => _accentColor;
  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;

  void updateSettings({String? themeMode, String? accentColor}) {
    bool hasChanges = false;
    
    if (themeMode != null && themeMode != _themeMode) {
      _themeMode = themeMode;
      hasChanges = true;
    }
    
    if (accentColor != null && accentColor != _accentColor) {
      _accentColor = accentColor;
      hasChanges = true;
    }
    
    if (hasChanges) {
      _saveToPrefs();
      notifyListeners();
    }
  }

  Future<void> _saveToPrefs() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _themeMode);
    await prefs.setString('accentColor', _accentColor);
  }

  // Load fallback settings from SharedPreferences only
  // This is used only as a fallback when Firestore is not available
  Future<void> loadFallbackSettings() async {
    if (_isLoaded) return; // Don't reload if already loaded
    
    _isLoading = true;
    notifyListeners();
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String newThemeMode = prefs.getString('themeMode') ?? 'system';
    String newAccentColor = prefs.getString('accentColor') ?? 'green';
    
    bool hasChanges = false;
    if (newThemeMode != _themeMode) {
      _themeMode = newThemeMode;
      hasChanges = true;
    }
    
    if (newAccentColor != _accentColor) {
      _accentColor = newAccentColor;
      hasChanges = true;
    }
    
    _isLoaded = true;
    _isLoading = false;
    
    if (hasChanges) {
      notifyListeners();
    }
  }

  // Load user-specific settings from Firestore after login
  Future<void> loadUserSettings(String userId) async {
    if (_isLoading) return; // Prevent multiple simultaneous loads
    
    _isLoading = true;
    notifyListeners();
    
    try {
      bool hasChanges = false;
      
      // Get user settings from Firestore
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('theme')
          .get();

      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null) {
          // Check for theme in Firestore document
          if (data.containsKey('theme') && data['theme'] != _themeMode) {
            _themeMode = data['theme'];
            hasChanges = true;
          }
          
          // Check for accentColor in Firestore document
          if (data.containsKey('accentColor') && data['accentColor'] != _accentColor) {
            _accentColor = data['accentColor'];
            hasChanges = true;
          }
          
          // Save to SharedPreferences as fallback for next time
          await _saveToPrefs();
        }
      } else {
        // If no settings doc exists in Firestore, create one with default settings
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('settings')
            .doc('theme')
            .set({
          'theme': _themeMode,
          'accentColor': _accentColor,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      
      _isLoaded = true;
      
      if (hasChanges) {
        notifyListeners();
      }
    } catch (e) {
      print('Error loading user settings from Firestore: $e');
      // Fall back to shared preferences if Firestore fails
      await loadFallbackSettings();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Save settings to Firestore
  Future<void> saveSettingsToFirestore(String userId) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('theme')
          .set({
        'theme': _themeMode,
        'accentColor': _accentColor,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      // Also update SharedPreferences as fallback
      await _saveToPrefs();
    } catch (e) {
      print('Error saving user settings to Firestore: $e');
    }
  }
}

// Add the splash screen class
class SplashScreen extends StatefulWidget {
  final bool hasSeenWelcome;
  
  const SplashScreen({
    Key? key,
    required this.hasSeenWelcome,
  }) : super(key: key);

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
      duration: const Duration(milliseconds: 2000),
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
    await Future.delayed(const Duration(milliseconds: 3000));
    
    if (!mounted) return;
    
    // Determine which screen to show based on welcome page and auth state
    if (!widget.hasSeenWelcome) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const WelcomePage()),
      );
    } else {
      // Check if user is logged in
      User? currentUser = FirebaseAuth.instance.currentUser;
      
      if (currentUser != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MainPage(username: '', userType: '')),
        );
      } else {
        // Check SharedPrefs as backup
        SharedPreferences prefs = await SharedPreferences.getInstance();
        bool isLoggedIn = prefs.getBool('is_logged_in') ?? false;
        
        if (isLoggedIn) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const MainPage(username: '', userType: '')),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const LoginPage()),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<UserSettingsProvider>(context);
    
    // Get the primary color based on the current accent color
    Color primaryColor = _getPrimaryColor(settingsProvider.accentColor);
    
    // Check if dark mode is active
    bool isDarkMode = settingsProvider.themeMode == 'dark' || 
      (settingsProvider.themeMode == 'system' && 
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    
    return Scaffold(
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[100],
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Plant loading animation
            const PlantLoadingIndicator(),
            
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
                    color: primaryColor,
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
                    color: isDarkMode ? Colors.white70 : Colors.black54,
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
  
  // Helper method to get color from accent color string
  Color _getPrimaryColor(String accentColor) {
    switch (accentColor) {
      case 'green':
        return Colors.green;
      case 'blue':
        return Colors.blue;
      case 'purple':
        return Colors.purple;
      case 'orange':
        return Colors.orange;
      case 'red':
        return Colors.red;
      default:
        return Colors.green;
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  await Firebase.initializeApp();
  
  // Configure Firestore settings to enable indexing
  FirebaseFirestore.instance.settings = Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  
  // Initialize date formatting for Arabic locale
  await initializeDateFormatting('ar', null);
  
  // Initialize notification service
  final notificationService = NotificationService();
  await notificationService.initialize();
   
  // Set up background message handling
  await notificationService.setupInteractedMessage();

  // Check if the user has seen the welcome page
  SharedPreferences prefs = await SharedPreferences.getInstance();
  bool hasSeenWelcome = prefs.getBool('has_seen_welcome') ?? false;

  // Create the settings provider
  final settingsProvider = UserSettingsProvider();
  
  // Load fallback settings in case Firestore is not available
  await settingsProvider.loadFallbackSettings();
  
  // Try to load user settings from Firestore if user is logged in
  User? currentUser = FirebaseAuth.instance.currentUser;
  if (currentUser != null) {
    await settingsProvider.loadUserSettings(currentUser.uid);
  }
  
  runApp(
    RestartWidget( // Wrap with RestartWidget to enable app restart
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider.value(value: settingsProvider),
        ],
        child: MyApp(
          hasSeenWelcome: hasSeenWelcome,
        ),
      ),
    ),
  );
}

class MyApp extends StatefulWidget {
  final bool hasSeenWelcome;
  
  const MyApp({
    Key? key,
    required this.hasSeenWelcome,
  }) : super(key: key);

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _currentThemeMode = ThemeMode.system;
  Color _primaryColor = Colors.green;
  bool _isInitialized = false;
  
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }
  
  Future<void> _initializeApp() async {
    final settingsProvider = Provider.of<UserSettingsProvider>(context, listen: false);
    
    // Get current user if available
    User? currentUser = FirebaseAuth.instance.currentUser;
    
    if (currentUser != null && !settingsProvider.isLoaded) {
      // Load user settings from Firestore
      await settingsProvider.loadUserSettings(currentUser.uid);
    }
    
    setState(() {
      _isInitialized = true;
    });
    
    // Set up the auth state listener for future logins/logouts
    FirebaseAuth.instance.userChanges().listen((User? user) {
      if (user != null) {
        // Load settings for new logins
        settingsProvider.loadUserSettings(user.uid);
      }
    });
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    final settingsProvider = Provider.of<UserSettingsProvider>(context);
    
    // Update theme values from provider
    _updateThemeMode(settingsProvider.themeMode);
    _updatePrimaryColor(settingsProvider.accentColor);
  }
  
  void _updateThemeMode(String themeMode) {
    _currentThemeMode = themeMode == 'light'
        ? ThemeMode.light
        : themeMode == 'dark'
            ? ThemeMode.dark
            : ThemeMode.system;
  }
  
  void _updatePrimaryColor(String accentColor) {
    switch (accentColor) {
      case 'green':
        _primaryColor = Colors.green;
        break;
      case 'blue':
        _primaryColor = Colors.blue;
        break;
      case 'purple':
        _primaryColor = Colors.purple;
        break;
      case 'orange':
        _primaryColor = Colors.orange;
        break;
      case 'red':
        _primaryColor = Colors.red;
        break;
      default:
        _primaryColor = Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Initialize user status manager to track online/offline status
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UserStatusManager().initialize(context);
    });
    
    return Directionality(
      textDirection: TextDirection.rtl, // Right-to-left for Arabic
      child: MaterialApp(
        navigatorKey: DeepLinkService.navigatorKey,
        title: 'Green Land',
        debugShowCheckedModeBanner: false,
        
        // Light theme
        theme: ThemeData(
          primaryColor: _primaryColor,
          primarySwatch: _getMaterialColor(_primaryColor),
          brightness: Brightness.light,
          scaffoldBackgroundColor: Colors.grey[100],
          appBarTheme: AppBarTheme(
            backgroundColor: _primaryColor,
            elevation: 2,
            foregroundColor: Colors.white,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
          textTheme: const TextTheme(
            bodyLarge: TextStyle(color: Colors.black87),
            bodyMedium: TextStyle(color: Colors.black87),
          ),
          cardColor: Colors.white,
          dividerColor: Colors.grey[200],
          fontFamily: 'Cairo',
        ),
        
        // Dark theme
        darkTheme: ThemeData(
          primaryColor: _primaryColor,
          primarySwatch: _getMaterialColor(_primaryColor),
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Colors.grey[900],
          appBarTheme: AppBarTheme(
            backgroundColor: _primaryColor,
            elevation: 0,
            foregroundColor: Colors.white,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
          textTheme: const TextTheme(
            bodyLarge: TextStyle(color: Colors.white),
            bodyMedium: TextStyle(color: Colors.white),
          ),
          cardColor: Colors.grey[850],
          dividerColor: Colors.grey[700],
          fontFamily: 'Cairo',
        ),
        
        themeMode: _currentThemeMode,
        
        // Use onGenerateRoute for deep linking and navigation
        onGenerateRoute: (settings) {
          // Extract route name and arguments
          final routeName = settings.name;
          final arguments = settings.arguments;
          
          // Handle different routes
          switch (routeName) {
            case '/notifications':
              return MaterialPageRoute(
                builder: (context) => NotificationsScreen(),
              );
              
            case '/chat':
              // If you have arguments for the chat screen
              if (arguments is Map<String, dynamic>) {
                return MaterialPageRoute(
                  builder: (context) => MessageWindow(
                    chatId: arguments['chatId'] ?? '',
                    otherUserId: arguments['otherUserId'] ?? '',
                    otherUserName: arguments['otherUserName'] ?? 'User', 
                    username: '', 
                    userId: null,
                  ),
                );
              }
              // Fallback if no arguments
              return MaterialPageRoute(
                builder: (context) => const MessageWindow(
                  chatId: '',
                  otherUserId: '',
                  otherUserName: 'User', 
                  username: '', 
                  userId: null,
                ),
              );
              
            case '/profile':
              // If you have arguments for the profile screen
              if (arguments is Map<String, dynamic>) {
                return MaterialPageRoute(
                  builder: (context) => UserProfilePage(
                    userId: arguments['userId'] ?? '', 
                    initialPostId: null,
                  ),
                );
              }
              // Fallback if no arguments
              return MaterialPageRoute(
                builder: (context) => const UserProfilePage(
                  userId: '', 
                  initialPostId: null,
                ),
              );
              
            case '/notification-test':
              return MaterialPageRoute(
                builder: (context) => NotificationTestScreen(),
              );
              
            default:
              // If the route is not found, return to home
              return MaterialPageRoute(
                builder: (context) => _determineInitialScreen(),
              );
          }
        },
        
        // Set home to the SplashScreen instead of _determineInitialScreen()
        home: SplashScreen(hasSeenWelcome: widget.hasSeenWelcome),
      ),
    );
  }

  // We'll keep this method for use with onGenerateRoute default case
  Widget _determineInitialScreen() {
    // If the user hasn't seen the welcome page, show it first
    if (!widget.hasSeenWelcome) {
      return const WelcomePage();
    }
    
    // Check current user state - this is synchronous and won't cause rebuilds
    final User? currentUser = FirebaseAuth.instance.currentUser;
    
    if (currentUser != null) {
      // User is already signed in
      return const MainPage(username: '', userType: '');
    } else {
      // No current user, check SharedPrefs as backup
      return FutureBuilder<bool>(
        future: _checkLoginState(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(
              body: Center(
                child: PlantLoadingIndicator(),
              ),
            );
          }
          
          final bool isLoggedIn = snapshot.data ?? false;
          
          if (isLoggedIn) {
            // SharedPrefs says logged in but Firebase doesn't - this is an edge case
            // Try to re-authenticate from stored credentials
            return const MainPage(username: '', userType: '');
          } else {
            return const LoginPage();
          }
        },
      );
    }
  }

  // Check login state from SharedPreferences
  Future<bool> _checkLoginState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool('is_logged_in') ?? false;
  }

  // Helper method to create MaterialColor from a single Color
  MaterialColor _getMaterialColor(Color color) {
    final int red = color.red;
    final int green = color.green;
    final int blue = color.blue;
    
    final Map<int, Color> shades = {
      50: Color.fromRGBO(red, green, blue, .1),
      100: Color.fromRGBO(red, green, blue, .2),
      200: Color.fromRGBO(red, green, blue, .3),
      300: Color.fromRGBO(red, green, blue, .4),
      400: Color.fromRGBO(red, green, blue, .5),
      500: Color.fromRGBO(red, green, blue, .6),
      600: Color.fromRGBO(red, green, blue, .7),
      700: Color.fromRGBO(red, green, blue, .8),
      800: Color.fromRGBO(red, green, blue, .9),
      900: Color.fromRGBO(red, green, blue, 1),
    };
    
    return MaterialColor(color.value, shades);
  }
}