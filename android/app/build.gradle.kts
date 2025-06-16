plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") // Google services plugin
}

android {
    namespace = "com.example.green_land_firebase"
    compileSdk = flutter.compileSdkVersion // Use Flutter's compileSdkVersion
    // Set the NDK version explicitly to avoid version mismatch issues
    ndkVersion = "27.0.12077973" // Update to match Firebase plugin requirements
    
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        // Enable coreLibraryDesugaring
        isCoreLibraryDesugaringEnabled = true
    }
    
    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }
    
    defaultConfig {
        applicationId = "com.example.green_land_firebase" // Your unique app ID
        
        // Update the minSdkVersion to 23 to be compatible with Firebase plugins
        minSdk = 24 // Set the minSdkVersion to 23 (or higher)
        
        targetSdk = flutter.targetSdkVersion // Use Flutter's target SDK version
        versionCode = flutter.versionCode // Use Flutter's version code
        versionName = flutter.versionName // Use Flutter's version name
    }
    
    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Ensure that the Flutter Gradle Plugin is correctly applied
flutter {
    source = "../.." // The relative path to your Flutter source directory
}

dependencies {
    // Update the desugaring dependency to 2.2.0 (which is above the required 2.1.4)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
