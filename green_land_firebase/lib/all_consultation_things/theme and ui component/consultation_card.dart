import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/consultation_status_badge.dart';
import 'package:intl/intl.dart';

class ConsultationCard extends StatelessWidget {
  final ConsultationModel consultation;
  final VoidCallback onTap;
  final bool isFarmer;

  const ConsultationCard({
    Key? key,
    required this.consultation,
    required this.onTap,
    required this.isFarmer, required bool isDarkMode, required Color primaryColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Format date and time
    final dateFormat = DateFormat('yyyy/MM/dd', 'ar');
    final timeFormat = DateFormat('hh:mm a', 'ar');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image with status badge overlay
            Stack(
              children: [
                // Image
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      consultation.imageUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: Colors.grey.shade300,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey.shade300,
                          child: const Center(
                            child: Icon(
                              Icons.error_outline,
                              color: AppTheme.errorColor,
                              size: 36,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                
                // Status Badge
                Positioned(
                  top: 12,
                  right: 12,
                  child: ConsultationStatusBadge(status: consultation.status),
                ),
              ],
            ),
            
            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    consultation.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  
                  // Person Information
                  Row(
                    children: [
                      const Icon(
                        Icons.person,
                        size: 16,
                        color: AppTheme.textSecondaryColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFarmer
                            ? 'المهندس: ${consultation.engineerName}'
                            : 'المزارع: ${consultation.farmerName}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  
                  // DateTime
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: AppTheme.textSecondaryColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${dateFormat.format(consultation.dateTime)} - ${timeFormat.format(consultation.dateTime)}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                  
                  // Modified indicator if date was changed
                  if (consultation.isDateTimeEdited) ...[
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Icon(
                          Icons.edit,
                          size: 16,
                          color: AppTheme.warningColor,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'تم تعديل الموعد',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: AppTheme.warningColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                  
                  // Created Date at the bottom
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      'تم الإنشاء: ${dateFormat.format(consultation.createdAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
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