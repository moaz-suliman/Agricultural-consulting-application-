import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

/// A reusable circular avatar that efficiently loads user profile images
class UserAvatar extends StatelessWidget {
  /// URL of the user's profile image
  final String? imageUrl;
  
  /// Username to display as fallback (first letter used)
  final String username;
  
  /// Size of the avatar (diameter)
  final double size;
  
  /// Callback when avatar is tapped
  final VoidCallback? onTap;
  
  /// Border color of the avatar
  final Color? borderColor;
  
  /// Border width of the avatar
  final double borderWidth;
  
  /// Background color of the avatar when no image is available
  final Color? backgroundColor;
  
  /// Text color for the initials when no image is available
  final Color textColor;

  const UserAvatar({
    Key? key,
    this.imageUrl,
    required this.username,
    this.size = 40,
    this.onTap,
    this.borderColor,
    this.borderWidth = 0,
    this.backgroundColor,
    this.textColor = Colors.white,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Default colors if not provided
    final actualBackgroundColor = backgroundColor ?? Theme.of(context).primaryColor;
    
    // Calculate the initial text size based on avatar size
    final double fontSize = size * 0.4;
    
    // Border decoration
    final BoxDecoration decoration = borderWidth > 0 
      ? BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor ?? Colors.white,
            width: borderWidth,
          ),
        )
      : BoxDecoration(shape: BoxShape.circle);
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: decoration,
        child: ClipOval(
          child: imageUrl != null && imageUrl!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: actualBackgroundColor,
                  child: Center(
                    child: SizedBox(
                      width: size / 3,
                      height: size / 3,
                      child: PlantLoadingIndicator(),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: actualBackgroundColor,
                  child: Center(
                    child: Text(
                      _getInitials(),
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: fontSize,
                      ),
                    ),
                  ),
                ),
              )
            : Container(
                color: actualBackgroundColor,
                child: Center(
                  child: Text(
                    _getInitials(),
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: fontSize,
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
  
  /// Extract the initials from the username
  String _getInitials() {
    if (username.isEmpty) return "?";
    
    // Get the first letter of the username and convert to uppercase
    return username[0].toUpperCase();
    
    // Alternative: get initials from first and last name if needed
    // final nameParts = username.split(' ');
    // if (nameParts.length > 1) {
    //   return '${nameParts[0][0]}${nameParts[1][0]}'.toUpperCase();
    // } else {
    //   return username[0].toUpperCase();
    // }
  }
}