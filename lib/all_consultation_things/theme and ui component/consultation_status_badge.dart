import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';

class ConsultationStatusBadge extends StatelessWidget {
  final String status;

  const ConsultationStatusBadge({
    Key? key,
    required this.status,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    Color textColor = Colors.white;
    IconData icon;

    // Set colors and icon based on status
    switch (status) {
      case ConsultationModel.STATUS_PENDING:
        backgroundColor = AppTheme.warningColor;
        icon = Icons.hourglass_empty;
        break;
      case ConsultationModel.STATUS_IN_PROGRESS:
        backgroundColor = AppTheme.infoColor;
        icon = Icons.sync;
        break;
      case ConsultationModel.STATUS_COMPLETED:
        backgroundColor = AppTheme.successColor;
        icon = Icons.check_circle;
        break;
      case ConsultationModel.STATUS_REJECTED:
        backgroundColor = AppTheme.errorColor;
        icon = Icons.cancel;
        break;
      default:
        backgroundColor = Colors.grey;
        icon = Icons.help_outline;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: textColor,
            size: 16,
          ),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}