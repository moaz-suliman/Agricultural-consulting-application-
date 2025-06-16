import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class RejectionReasonDialog extends StatefulWidget {
  final Function(String) onSubmitRejection;
  
  const RejectionReasonDialog({
    Key? key,
    required this.onSubmitRejection, required bool isDarkMode, required Color primaryColor,
  }) : super(key: key);

  @override
  State<RejectionReasonDialog> createState() => _RejectionReasonDialogState();
}

class _RejectionReasonDialogState extends State<RejectionReasonDialog> {
  final TextEditingController _reasonController = TextEditingController();
  bool _isSubmitting = false;
  
  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }
  
  void _submitReason() {
    final reason = _reasonController.text.trim();
    
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى كتابة سبب الرفض'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    
    setState(() {
      _isSubmitting = true;
    });
    
    widget.onSubmitRejection(reason);
  }
  
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'سبب رفض الاستشارة',
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'يرجى توضيح سبب رفض هذه الاستشارة للمزارع',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _reasonController,
            decoration: const InputDecoration(
              labelText: 'سبب الرفض',
              hintText: 'اكتب سبب رفض الاستشارة هنا',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            ),
            maxLines: 4,
            textAlign: TextAlign.right,
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.textSecondaryColor,
          ),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _submitReason,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.errorColor,
            foregroundColor: Colors.white,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: PlantLoadingIndicator(),
                )
              : const Text('تأكيد الرفض'),
        ),
      ],
    );
  }
}