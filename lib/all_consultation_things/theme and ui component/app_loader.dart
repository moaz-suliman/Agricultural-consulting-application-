import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class AppLoader extends StatelessWidget {
  final String message;
  
  const AppLoader({
    Key? key,
    this.message = 'جاري التحميل...', required Color color,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
           PlantLoadingIndicator(),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                color: AppTheme.textSecondaryColor,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}