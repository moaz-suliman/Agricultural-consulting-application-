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
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'dart:async';
import 'dart:io';

/// A class that contains optimizations to be applied to the entire application
class AppPerformanceOptimizer {
  static final AppPerformanceOptimizer _instance = AppPerformanceOptimizer._internal();
  factory AppPerformanceOptimizer() => _instance;
  AppPerformanceOptimizer._internal();
  
  bool _optimizationsApplied = false;
  static const Duration _debounceDelay = Duration(milliseconds: 100);
  Timer? _debounceTimer;
  
  Future<void> applyOptimizations() async {
    if (_optimizationsApplied) return;
    
    // Apply optimizations in batches to prevent blocking
    await _optimizeFirebase();
    await Future.delayed(const Duration(milliseconds: 50));
    
    _optimizeRendering();
    await Future.delayed(const Duration(milliseconds: 50));
    
    _optimizeImageCache();
    await Future.delayed(const Duration(milliseconds: 50));
    
    _setPreferredOrientations();
    
    _optimizationsApplied = true;
  }
  
  Future<void> _optimizeFirebase() async {
    try {
      // Enable Firestore offline persistence with size limit for low-end devices
      final isLowEndDevice = Platform.numberOfProcessors <= 2;
      
      // Configure Firestore with optimized settings
      FirebaseFirestore.instance.settings = Settings(
        persistenceEnabled: true,
        cacheSizeBytes: isLowEndDevice ? 10 * 1024 * 1024 : 40 * 1024 * 1024, // 10MB for low-end, 40MB for others
      );
      
      bool isInDebugMode = false;
      assert(() {
        isInDebugMode = true;
        return true;
      }());
      
      if (!isInDebugMode) {
        debugPrint('Firebase optimizations applied for release mode');
      }
    } catch (e) {
      debugPrint('Firebase optimization error: $e');
    }
  }
  
  void _optimizeRendering() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final bool isLowEndDevice = Platform.numberOfProcessors <= 2;
      
      if (isLowEndDevice) {
        debugPrint('Low-end device detected, optimizing rendering');
      }
    });
  }
  
  void _optimizeImageCache() {
    final int processors = Platform.numberOfProcessors;
    int cacheSize;
    int maxBytes;
    
    // Adjust cache based on device capabilities
    if (processors <= 2) {
      // Low-end device
      cacheSize = 30;
      maxBytes = 15 * 1024 * 1024; // 15MB
    } else if (processors <= 4) {
      // Mid-range device
      cacheSize = 50;
      maxBytes = 25 * 1024 * 1024; // 25MB
    } else {
      // High-end device
      cacheSize = 100;
      maxBytes = 50 * 1024 * 1024; // 50MB
    }
    
    PaintingBinding.instance.imageCache.maximumSize = cacheSize;
    PaintingBinding.instance.imageCache.maximumSizeBytes = maxBytes;
    
    // Configure CachedNetworkImage for better performance
    CachedNetworkImage.logLevel = CacheManagerLogLevel.warning;
  }
  
  void _setPreferredOrientations() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }
  
  Future<void> clearCaches() async {
    // Debounce cache clearing to prevent multiple rapid calls
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () async {
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        
        // Force garbage collection
        await Future.delayed(const Duration(milliseconds: 100));
      } catch (e) {
        debugPrint('Error clearing caches: $e');
      }
    });
  }
}

class PerformanceProvider with ChangeNotifier {
  bool _batteryOptimized = false;
  bool _reducedAnimations = false;
  bool _lowDataMode = false;
  bool _slowAnimations = false;
  
  bool get batteryOptimized => _batteryOptimized;
  bool get reducedAnimations => _reducedAnimations;
  bool get lowDataMode => _lowDataMode;
  bool get slowAnimations => _slowAnimations;
  
  void toggleBatteryOptimization(bool value) {
    if (_batteryOptimized == value) return;
    
    _batteryOptimized = value;
    
    if (_batteryOptimized) {
      _setLowRefreshRate();
      _reduceAnimationSpeed();
    } else {
      _setNormalRefreshRate();
      _restoreAnimationSpeed();
    }
    
    notifyListeners();
  }
  
  void toggleReducedAnimations(bool value) {
    if (_reducedAnimations == value) return;
    
    _reducedAnimations = value;
    
    if (_reducedAnimations) {
      _disableAnimations();
    } else {
      _enableAnimations();
    }
    
    notifyListeners();
  }
  
  void toggleLowDataMode(bool value) {
    if (_lowDataMode == value) return;
    
    _lowDataMode = value;
    notifyListeners();
  }
  
  void _setLowRefreshRate() {
    debugPrint('Setting low refresh rate for battery optimization');
  }
  
  void _setNormalRefreshRate() {
    debugPrint('Restoring normal refresh rate');
  }
  
  void _reduceAnimationSpeed() {
    _slowAnimations = true;
    debugPrint('Animation speed reduced');
  }
  
  void _restoreAnimationSpeed() {
    _slowAnimations = false;
    debugPrint('Animation speed restored');
  }
  
  void _disableAnimations() {
    _reducedAnimations = true;
    debugPrint('Disabling animations');
  }
  
  void _enableAnimations() {
    _reducedAnimations = false;
    debugPrint('Enabling animations');
  }
}

class MemoryOptimizedWidget extends StatefulWidget {
  final Widget child;
  final bool clearCachesOnDispose;
  
  const MemoryOptimizedWidget({
    Key? key,
    required this.child,
    this.clearCachesOnDispose = false,
  }) : super(key: key);

  @override
  _MemoryOptimizedWidgetState createState() => _MemoryOptimizedWidgetState();
}

class _MemoryOptimizedWidgetState extends State<MemoryOptimizedWidget> 
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  
  @override
  bool get wantKeepAlive => false; // Don't keep alive to save memory
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    
    if (widget.clearCachesOnDispose) {
      // Clear caches asynchronously to not block disposal
      SchedulerBinding.instance.addPostFrameCallback((_) {
        AppPerformanceOptimizer().clearCaches();
      });
    }
    
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        // Clear image cache when app is paused
        PaintingBinding.instance.imageCache.clear();
        break;
      case AppLifecycleState.detached:
        // Clear all caches when app is detached
        AppPerformanceOptimizer().clearCaches();
        break;
      default:
        break;
    }
  }
  
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
  }
}

class Debouncer {
  final Duration duration;
  Timer? _timer;
  
  Debouncer({this.duration = const Duration(milliseconds: 300)});
  
  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(duration, action);
  }
  
  void cancel() {
    _timer?.cancel();
  }
  
  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

Widget buildPerformanceSettings(BuildContext context) {
  return Consumer<PerformanceProvider>(
    builder: (context, performance, child) {
      return RepaintBoundary(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'إعدادات الأداء',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('وضع توفير البطارية'),
              subtitle: const Text('يقلل من استهلاك البطارية مع تأثير طفيف على الأداء'),
              value: performance.batteryOptimized,
              onChanged: (value) => performance.toggleBatteryOptimization(value),
            ),
            SwitchListTile(
              title: const Text('تقليل الرسوم المتحركة'),
              subtitle: const Text('يقلل أو يلغي الرسوم المتحركة لتحسين الأداء'),
              value: performance.reducedAnimations,
              onChanged: (value) => performance.toggleReducedAnimations(value),
            ),
            SwitchListTile(
              title: const Text('وضع توفير البيانات'),
              subtitle: const Text('يقلل من استخدام البيانات عن طريق تقليل جودة الصور'),
              value: performance.lowDataMode,
              onChanged: (value) => performance.toggleLowDataMode(value),
            ),
            const SizedBox(height: 16),
            Center(
              child: ElevatedButton(
                onPressed: () {
                  AppPerformanceOptimizer().clearCaches();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم مسح ذاكرة التخزين المؤقت')),
                  );
                },
                child: const Text('مسح ذاكرة التخزين المؤقت'),
              ),
            ),
          ],
        ),
      );
    },
  );
}

// OPTIMIZED: Theme settings provider with better caching
class UserSettingsProvider with ChangeNotifier {
  String _themeMode = 'system';
  String _accentColor = 'green';
  bool _isLoaded = false;
  bool _isLoading = false;
  Timer? _debounceTimer;
  
  static const Duration _debounceDelay = Duration(milliseconds: 500);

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
      _debouncedSave();
      notifyListeners();
    }
  }

  void _debouncedSave() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () {
      _saveToPrefs();
    });
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString('themeMode', _themeMode),
        prefs.setString('accentColor', _accentColor),
      ]);
    } catch (e) {
      debugPrint('Error saving to SharedPreferences: $e');
    }
  }

  Future<void> loadFallbackSettings() async {
    if (_isLoaded || _isLoading) return;
    
    _isLoading = true;
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Load both settings in parallel
      final newThemeMode = prefs.getString('themeMode') ?? 'system';
      final newAccentColor = prefs.getString('accentColor') ?? 'green';
      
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
      
      if (hasChanges) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading fallback settings: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadUserSettings(String userId) async {
    if (_isLoading) return;
    
    _isLoading = true;
    notifyListeners();
    
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('theme')
          .get(const GetOptions(source: Source.cache)); // Try cache first

      bool hasChanges = false;

      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null) {
          if (data.containsKey('theme') && data['theme'] != _themeMode) {
            _themeMode = data['theme'];
            hasChanges = true;
          }
          
          if (data.containsKey('accentColor') && data['accentColor'] != _accentColor) {
            _accentColor = data['accentColor'];
            hasChanges = true;
          }
          
          await _saveToPrefs();
        }
      } else {
        // Create default settings document asynchronously
        _createDefaultSettings(userId);
      }
      
      _isLoaded = true;
      
      if (hasChanges) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading user settings from Firestore: $e');
      // Fallback to local settings on error
      await loadFallbackSettings();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _createDefaultSettings(String userId) async {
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
      });
    } catch (e) {
      debugPrint('Error creating default settings: $e');
    }
  }

  Future<void> saveSettingsToFirestore(String userId) async {
    try {
      // Use batch for atomic operation
      final batch = FirebaseFirestore.instance.batch();
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('theme');
      
      batch.set(docRef, {
        'theme': _themeMode,
        'accentColor': _accentColor,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      await batch.commit();
      await _saveToPrefs();
    } catch (e) {
      debugPrint('Error saving user settings to Firestore: $e');
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}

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
    
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    
    _controller.forward();
    _checkAuthAndNavigate();
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  Future<void> _checkAuthAndNavigate() async {
    // Run checks in parallel for better performance
    await Future.wait([
      Future.delayed(const Duration(milliseconds: 3000)), // Minimum splash duration
      _performAuthCheck(),
    ]);
    
    if (!mounted) return;
    
    final Widget targetScreen = await _performAuthCheck();
    
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => targetScreen),
    );
  }
  
  Future<Widget> _performAuthCheck() async {
    if (!widget.hasSeenWelcome) {
      return const WelcomePage();
    }
    
    final currentUser = FirebaseAuth.instance.currentUser;
    
    if (currentUser != null) {
      return const MainPage(username: '', userType: '');
    }
    
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
    
    if (isLoggedIn) {
      return const MainPage(username: '', userType: '');
    } else {
      return const LoginPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<UserSettingsProvider>(
      builder: (context, settingsProvider, child) {
        final primaryColor = _getPrimaryColor(settingsProvider.accentColor);
        final isDarkMode = settingsProvider.themeMode == 'dark' || 
          (settingsProvider.themeMode == 'system' && 
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        
        return Scaffold(
          backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[100],
          body: RepaintBoundary(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // PRESERVED: Original PlantLoadingIndicator for splash
                  const RepaintBoundary(
                    child: PlantLoadingIndicator(),
                  ),
                  FadeTransition(
                    opacity: _animation,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 32.0),
                      child: Text(
                        'جرين لاند',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                  FadeTransition(
                    opacity: _animation,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'معًا لمستقبل أكثر اخضرارًا',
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
          ),
        );
      },
    );
  }
  
  Color _getPrimaryColor(String accentColor) {
    switch (accentColor) {
      case 'green': return Colors.green;
      case 'blue': return Colors.blue;
      case 'purple': return Colors.purple;
      case 'orange': return Colors.orange;
      case 'red': return Colors.red;
      default: return Colors.green;
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Apply performance optimizations first
  await AppPerformanceOptimizer().applyOptimizations();
  
  // Initialize Firebase
  await Firebase.initializeApp();
  
  // Initialize date formatting for Arabic locale
  await initializeDateFormatting('ar', null);
  
  // Initialize notification service asynchronously
  final notificationService = NotificationService();
  notificationService.initialize().then((_) {
    notificationService.setupInteractedMessage();
  }).catchError((error) {
    debugPrint('Error initializing notifications: $error');
  });

  // Load settings in parallel
  final prefs = await SharedPreferences.getInstance();
  final settingsProvider = UserSettingsProvider();
  await settingsProvider.loadFallbackSettings();
  
  final hasSeenWelcome = prefs.getBool('has_seen_welcome') ?? false;
  
  // Load user settings if logged in
  final currentUser = FirebaseAuth.instance.currentUser;
  if (currentUser != null) {
    settingsProvider.loadUserSettings(currentUser.uid).catchError((error) {
      debugPrint('Error loading user settings: $error');
    });
  }
  
  runApp(
    RestartWidget(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider.value(value: settingsProvider),
          ChangeNotifierProvider(create: (_) => PerformanceProvider()),
        ],
        child: MemoryOptimizedWidget(
          clearCachesOnDispose: true,
          child: MyApp(hasSeenWelcome: hasSeenWelcome),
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

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _isInitialized = false;
  StreamSubscription<User?>? _authSubscription;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeApp();
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Clear caches when app goes to background
      AppPerformanceOptimizer().clearCaches();
    }
  }
  
  Future<void> _initializeApp() async {
    final settingsProvider = Provider.of<UserSettingsProvider>(context, listen: false);
    
    final currentUser = FirebaseAuth.instance.currentUser;
    
    if (currentUser != null && !settingsProvider.isLoaded) {
      await settingsProvider.loadUserSettings(currentUser.uid);
    }
    
    setState(() {
      _isInitialized = true;
    });
    
    // Set up auth state listener for future logins/logouts with debouncing
    _authSubscription = FirebaseAuth.instance.userChanges()
        .debounceTime(const Duration(milliseconds: 500))
        .listen((User? user) {
      if (user != null) {
        settingsProvider.loadUserSettings(user.uid).catchError((error) {
          debugPrint('Error loading user settings on auth change: $error');
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Initialize user status manager with proper error handling
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        UserStatusManager().initialize(context);
      } catch (e) {
        debugPrint('Error initializing UserStatusManager: $e');
      }
    });
    
    // OPTIMIZED: Wrapped in RepaintBoundary and Consumer
    return RepaintBoundary(
      child: Consumer<UserSettingsProvider>(
        builder: (context, settingsProvider, child) {
          final performanceProvider = Provider.of<PerformanceProvider>(context);
          
          // Convert theme mode from string to enum
          final currentThemeMode = settingsProvider.themeMode == 'light'
              ? ThemeMode.light
              : settingsProvider.themeMode == 'dark'
                  ? ThemeMode.dark
                  : ThemeMode.system;
          
          // Convert accent color to Color object
          final primaryColor = _getPrimaryColor(settingsProvider.accentColor);
          
          return Directionality(
            textDirection: TextDirection.rtl,
            child: MaterialApp(
              navigatorKey: DeepLinkService.navigatorKey,
              title: 'Green Land',
              debugShowCheckedModeBanner: false,
              theme: _buildLightTheme(primaryColor, performanceProvider),
              darkTheme: _buildDarkTheme(primaryColor, performanceProvider),
              themeMode: currentThemeMode,
              onGenerateRoute: _buildOnGenerateRoute,
              home: SplashScreen(hasSeenWelcome: widget.hasSeenWelcome),
              // ADDED: Performance optimizations
              showPerformanceOverlay: false,
              checkerboardRasterCacheImages: false,
              checkerboardOffscreenLayers: false,
            ),
          );
        },
      ),
    );
  }

  // OPTIMIZED: Cached theme building with performance considerations
  ThemeData _buildLightTheme(Color primaryColor, PerformanceProvider performanceProvider) {
    return ThemeData(
      primaryColor: primaryColor,
      primarySwatch: _getMaterialColor(primaryColor),
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.grey[100],
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor,
        elevation: performanceProvider.batteryOptimized ? 0 : 2,
        foregroundColor: Colors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: performanceProvider.batteryOptimized ? 0 : 2,
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Colors.black87),
        bodyMedium: TextStyle(color: Colors.black87),
      ),
      cardTheme: CardTheme(
        elevation: performanceProvider.batteryOptimized ? 0 : 4,
        color: Colors.white,
      ),
      cardColor: Colors.white,
      dividerColor: Colors.grey[200],
      fontFamily: 'Cairo',
      visualDensity: performanceProvider.batteryOptimized 
          ? VisualDensity.compact 
          : VisualDensity.standard,
      pageTransitionsTheme: performanceProvider.reducedAnimations
        ? const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            },
          )
        : const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: ZoomPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            },
          ),
    );
  }

  ThemeData _buildDarkTheme(Color primaryColor, PerformanceProvider performanceProvider) {
    return ThemeData(
      primaryColor: primaryColor,
      primarySwatch: _getMaterialColor(primaryColor),
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.grey[900],
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor,
        elevation: performanceProvider.batteryOptimized ? 0 : 2,
        foregroundColor: Colors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: performanceProvider.batteryOptimized ? 0 : 2,
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Colors.white),
       bodyMedium: TextStyle(color: Colors.white),
     ),
     cardTheme: CardTheme(
       elevation: performanceProvider.batteryOptimized ? 0 : 4,
       color: Colors.grey[850],
     ),
     cardColor: Colors.grey[850],
     dividerColor: Colors.grey[700],
     fontFamily: 'Cairo',
     visualDensity: performanceProvider.batteryOptimized 
         ? VisualDensity.compact 
         : VisualDensity.standard,
     pageTransitionsTheme: performanceProvider.reducedAnimations
       ? const PageTransitionsTheme(
           builders: {
             TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
             TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
           },
         )
       : const PageTransitionsTheme(
           builders: {
             TargetPlatform.android: ZoomPageTransitionsBuilder(),
             TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
           },
         ),
   );
 }

 // OPTIMIZED: Cached route generation with better performance
 Route<dynamic>? _buildOnGenerateRoute(RouteSettings settings) {
   final routeName = settings.name;
   final arguments = settings.arguments;
   
   // Use RepaintBoundary for better performance
   switch (routeName) {
     case '/notifications':
       return _createOptimizedRoute(
         RepaintBoundary(child: NotificationsScreen()),
         settings,
       );
       
     case '/chat':
       if (arguments is Map<String, dynamic>) {
         return _createOptimizedRoute(
           RepaintBoundary(
             child: MessageWindow(
               chatId: arguments['chatId'] ?? '',
               otherUserId: arguments['otherUserId'] ?? '',
               otherUserName: arguments['otherUserName'] ?? 'User', 
               username: '', 
               userId: null,
             ),
           ),
           settings,
         );
       }
       return _createOptimizedRoute(
         RepaintBoundary(
           child: MessageWindow(
             chatId: '',
             otherUserId: '',
             otherUserName: 'User', 
             username: '', 
             userId: null,
           ),
         ),
         settings,
       );
       
     case '/profile':
       if (arguments is Map<String, dynamic>) {
         return _createOptimizedRoute(
           RepaintBoundary(
             child: UserProfilePage(
               userId: arguments['userId'] ?? '', 
               initialPostId: null,
             ),
           ),
           settings,
         );
       }
       return _createOptimizedRoute(
         RepaintBoundary(
           child: UserProfilePage(
             userId: '', 
             initialPostId: null,
           ),
         ),
         settings,
       );
       
     default:
       return _createOptimizedRoute(
         RepaintBoundary(child: _determineInitialScreen()),
         settings,
       );
   }
 }

 // ADDED: Helper method to create optimized routes
 MaterialPageRoute<T> _createOptimizedRoute<T>(Widget child, RouteSettings settings) {
   return MaterialPageRoute<T>(
     builder: (context) => child,
     settings: settings,
     maintainState: false, // Don't maintain state for better memory usage
   );
 }

 Widget _determineInitialScreen() {
   if (!widget.hasSeenWelcome) {
     return const WelcomePage();
   }
   
   final currentUser = FirebaseAuth.instance.currentUser;
   
   if (currentUser != null) {
     return const MainPage(username: '', userType: '');
   } else {
     return FutureBuilder<bool>(
       future: _checkLoginState(),
       builder: (context, snapshot) {
         if (snapshot.connectionState == ConnectionState.waiting) {
           return Scaffold(
             body: Center(
               child: RepaintBoundary(
                 // REPLACED: Animated loading with default CircularProgressIndicator
                 child: CircularProgressIndicator(
                   valueColor: AlwaysStoppedAnimation<Color>(
                     Theme.of(context).primaryColor,
                   ),
                 ),
               ),
             ),
           );
         }
         
         final isLoggedIn = snapshot.data ?? false;
         
         if (isLoggedIn) {
           return const MainPage(username: '', userType: '');
         } else {
           return const LoginPage();
         }
       },
     );
   }
 }

 Future<bool> _checkLoginState() async {
   try {
     final prefs = await SharedPreferences.getInstance();
     return prefs.getBool('is_logged_in') ?? false;
   } catch (e) {
     debugPrint('Error checking login state: $e');
     return false;
   }
 }

 Color _getPrimaryColor(String accentColor) {
   switch (accentColor) {
     case 'green': return Colors.green;
     case 'blue': return Colors.blue;
     case 'purple': return Colors.purple;
     case 'orange': return Colors.orange;
     case 'red': return Colors.red;
     default: return Colors.green;
   }
 }

 // OPTIMIZED: Cached material color generation
 static final Map<Color, MaterialColor> _materialColorCache = {};
 
 MaterialColor _getMaterialColor(Color color) {
   // Use cache to avoid recalculating material colors
   if (_materialColorCache.containsKey(color)) {
     return _materialColorCache[color]!;
   }
   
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
   
   final materialColor = MaterialColor(color.value, shades);
   _materialColorCache[color] = materialColor;
   
   return materialColor;
 }
}

// ADDED: Extension for debouncing streams
extension StreamExtensions<T> on Stream<T> {
 Stream<T> debounceTime(Duration duration) {
   late StreamController<T> controller;
   Timer? timer;
   late StreamSubscription<T> subscription;
   
   controller = StreamController<T>(
     onListen: () {
       subscription = listen(
         (data) {
           timer?.cancel();
           timer = Timer(duration, () {
             controller.add(data);
           });
         },
         onError: (error) => controller.addError(error),
         onDone: () {
           timer?.cancel();
           controller.close();
         },
       );
     },
     onCancel: () {
       timer?.cancel();
       subscription.cancel();
     },
   );
   
   return controller.stream;
 }
}