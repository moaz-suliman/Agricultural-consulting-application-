import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/message_model.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:intl/intl.dart';

class MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isCurrentUser;
  
  const MessageBubble({
    Key? key,
    required this.message,
    required this.isCurrentUser,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Format time
    final timeFormat = DateFormat('hh:mm a', 'ar');
    final timeString = timeFormat.format(message.createdAt);
    
    return Align(
      alignment: isCurrentUser ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          padding: message.contentType == MessageModel.TYPE_TEXT
              ? const EdgeInsets.all(12)
              : const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isCurrentUser ? AppTheme.primaryColor : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                spreadRadius: 1,
              ),
            ],
            border: !isCurrentUser
                ? Border.all(color: Colors.grey.shade200)
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sender Name (show only for group chats or if needed)
              if (!isCurrentUser) ...[
                Text(
                  message.senderName,
                  style: TextStyle(
                    color: isCurrentUser ? Colors.white70 : AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              
              // Message Content
              if (message.contentType == MessageModel.TYPE_TEXT)
                Text(
                  message.content,
                  style: TextStyle(
                    color: isCurrentUser ? Colors.white : AppTheme.textPrimaryColor,
                    fontSize: 16,
                  ),
                )
              else if (message.contentType == MessageModel.TYPE_IMAGE)
                GestureDetector(
                  onTap: () {
                    // Show full image in a dialog
                    showDialog(
                      context: context,
                      builder: (context) {
                        return Dialog(
                          insetPadding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppBar(
                                title: const Text('الصورة'),
                                backgroundColor: Colors.black,
                                leading: IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                              InteractiveViewer(
                                child: Image.network(
                                  message.content,
                                  fit: BoxFit.contain,
                                  loadingBuilder: (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Center(
                                      child: CircularProgressIndicator(
                                        value: loadingProgress.expectedTotalBytes != null
                                            ? loadingProgress.cumulativeBytesLoaded /
                                                loadingProgress.expectedTotalBytes!
                                            : null,
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Center(
                                      child: Icon(
                                        Icons.error,
                                        color: AppTheme.errorColor,
                                        size: 48,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      message.content,
                      fit: BoxFit.cover,
                      width: 200,
                      height: 200,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return SizedBox(
                          width: 200,
                          height: 200,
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
                          width: 200,
                          height: 200,
                          color: Colors.grey.shade300,
                          child: const Icon(
                            Icons.error,
                            color: AppTheme.errorColor,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              
              // Time
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  timeString,
                  style: TextStyle(
                    color: isCurrentUser ? Colors.white70 : Colors.grey,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}