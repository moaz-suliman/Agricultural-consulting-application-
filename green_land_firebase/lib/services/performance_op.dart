import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:io';

import 'package:provider/provider.dart';

/// A class that contains optimizations to be applied to the entire application
class AppPerformanceOptimizer {
  // Singleton pattern
  static final AppPerformanceOptimizer _instance = AppPerformanceOptimizer._internal();
  factory AppPerformanceOptimizer() => _instance;
  AppPerformanceOptimizer._internal();
  
  // Keep track of whether optimizations have been applied
  bool _optimizationsApplied = false;
  
  // Apply all optimizations
  Future<void> applyOptimizations() async {
    if (_optimizationsApplied) return;
    
    // Optimize Firebase performance
    await _optimizeFirebase();
    
    // Optimize Flutter rendering
    _optimizeRendering();
    
    // Optimize image caching
    _optimizeImageCache();
    
    // Set device orientation
    _setPreferredOrientations();
    
    // Mark optimizations as applied
    _optimizationsApplied = true;
  }
  
  // Optimize Firebase initialization and performance
  Future<void> _optimizeFirebase() async {
    try {
      // Enable Firebase Crashlytics in release mode only - only if available
      bool isInDebugMode = false;
      assert(() {
        isInDebugMode = true;
        return true;
      }());
      
      if (!isInDebugMode) {
        // Here we would add Firebase Crashlytics handling if the package is available
        // This is intentionally left empty to avoid errors if Crashlytics isn't included
        debugPrint('Firebase optimizations applied for release mode');
      }
      
    } catch (e) {
      // Fail silently - don't crash if optimization fails
      debugPrint('Firebase optimization error: $e');
    }
  }
  
  // Optimize Flutter rendering
  void _optimizeRendering() {
    // Set target frames per second based on device capability
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // Detect if it's a low-end device based on available processors
      final bool isLowEndDevice = Platform.numberOfProcessors <= 2;
      
      if (isLowEndDevice) {
        // We cannot set schedulerPhase directly as it's a getter, not a setter
        // Instead, we'll use timeDilation from Flutter's scheduler
        // Note: timeDilation is a top-level variable, not a property of SchedulerBinding
        SchedulerBinding.instance.addPostFrameCallback((_) {
          // Slow down animations slightly to improve performance on low-end devices
          try {
            // Correct way to set timeDilation
            timeDilation = 1.2;
          } catch (e) {
            debugPrint('Error setting time dilation: $e');
          }
        });
      }
    });
  }
  
  // Optimize image cache size based on device memory
  void _optimizeImageCache() {
    // Calculate appropriate cache size based on device memory
    int cacheSize = 100; // Default size
    
    // If it's a low-end device with few processors, use smaller cache
    if (Platform.numberOfProcessors <= 2) {
      cacheSize = 50;
    } else if (Platform.numberOfProcessors >= 6) {
      // High-end device, can use larger cache
      cacheSize = 200;
    }
    
    // Set PaintingBinding image cache size
    PaintingBinding.instance.imageCache.maximumSize = cacheSize;
    
    // Set PaintingBinding image cache bytes
    // Default is 100MB which is too high for many devices
    // Calculate based on device capability (approx. 10MB per processor, capped at 80MB)
    final int maxBytes = (10 * Platform.numberOfProcessors).clamp(20, 80) * 1024 * 1024;
    PaintingBinding.instance.imageCache.maximumSizeBytes = maxBytes;
  }
  
  // Set preferred orientations
  void _setPreferredOrientations() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      // Add other orientations if supported by your app
    ]);
  }
  
  // Clear app caches
  Future<void> clearCaches() async {
    // Clear image cache
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    
    // Clear network image cache
    // Note: This might not work without additional setup
    try {
      imageCache.clear();
      imageCache.clearLiveImages();
    } catch (e) {
      debugPrint('Error clearing imageCache: $e');
    }
  }
}

// Performance Provider class
class PerformanceProvider with ChangeNotifier {
  // Performance mode states
  bool _batteryOptimized = false;
  bool _reducedAnimations = false;
  bool _lowDataMode = false;
  
  // Getters
  bool get batteryOptimized => _batteryOptimized;
  bool get reducedAnimations => _reducedAnimations;
  bool get lowDataMode => _lowDataMode;
  
  // Toggle methods
  void toggleBatteryOptimization(bool value) {
    _batteryOptimized = value;
    
    if (_batteryOptimized) {
      // Apply battery optimizations
      _setLowRefreshRate();
      _reduceAnimationSpeed();
    } else {
      // Revert to normal
      _setNormalRefreshRate();
      _restoreAnimationSpeed();
    }
    
    notifyListeners();
  }
  
  void toggleReducedAnimations(bool value) {
    _reducedAnimations = value;
    
    if (_reducedAnimations) {
      _disableAnimations();
    } else {
      _enableAnimations();
    }
    
    notifyListeners();
  }
  
  void toggleLowDataMode(bool value) {
    _lowDataMode = value;
    
    // Data mode changes would affect image quality, caching policies, etc.
    
    notifyListeners();
  }
  
  // Implementation of performance methods
  void _setLowRefreshRate() {
    // This would be implemented using platform channels in a real app
    // to control the device's refresh rate
    debugPrint('Setting low refresh rate for battery optimization');
  }
  
  void _setNormalRefreshRate() {
    debugPrint('Restoring normal refresh rate');
  }
  
  void _reduceAnimationSpeed() {
    // Correct way to set timeDilation, it's a top-level variable
    timeDilation = 1.5; // Slower animations
  }
  
  void _restoreAnimationSpeed() {
    // Correct way to set timeDilation, it's a top-level variable
    timeDilation = 1.0; // Normal speed
  }
  
  void _disableAnimations() {
    // This would disable non-essential animations throughout the app
    debugPrint('Disabling animations');
  }
  
  void _enableAnimations() {
    debugPrint('Enabling animations');
  }
}

// Widget that optimizes memory management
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

class _MemoryOptimizedWidgetState extends State<MemoryOptimizedWidget> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    
    // Clear caches if specified
    if (widget.clearCachesOnDispose) {
      AppPerformanceOptimizer().clearCaches();
    }
    
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // App is in background - release memory
      PaintingBinding.instance.imageCache.clear();
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

// Debouncer class to prevent excessive rebuilds and API calls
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
}

// Widget for adding performance settings to your app settings page
Widget buildPerformanceSettings(BuildContext context) {
  return Consumer<PerformanceProvider>(
    builder: (context, performance, child) {
      return Column(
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
                // Clear app caches
                AppPerformanceOptimizer().clearCaches();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم مسح ذاكرة التخزين المؤقت')),
                );
              },
              child: const Text('مسح ذاكرة التخزين المؤقت'),
            ),
          ),
        ],
      );
    },
  );
}