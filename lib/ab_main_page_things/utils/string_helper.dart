class StringHelper {
  /// Translate user types to Arabic
  static String getUserTypeInArabic(String userType) {
    // Convert userType to lowercase for case-insensitive comparison
    final type = userType.toLowerCase();
    
    // Map of English user types to Arabic translations
    switch (type) {
      case 'user':
        return 'مستخدم';
      case 'admin':
        return 'مدير';
      case 'moderator':
        return 'مشرف';
      case 'expert':
        return 'خبير';
      case 'consultant':
        return 'مستشار';
      case 'farmer':
        return 'مزارع';
      case 'agricultural engineer':
        return 'مهندس زراعي';
      case 'botanist':
        return 'عالم نبات';
      case 'gardener':
        return 'بستاني';
      case 'specialist':
        return 'متخصص';
      case 'professional':
        return 'محترف';
      case 'guest':
        return 'زائر';
      default:
        // If no matching translation is found, return the original userType
        return userType;
    }
  }
}