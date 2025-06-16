import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class RatingDialog extends StatefulWidget {
  final Function(double) onRatingSubmitted;
  final String consultationId;
  final String engineerId;
  
  const RatingDialog({
    Key? key,
    required this.onRatingSubmitted,
    required this.consultationId,
    required this.engineerId,
  }) : super(key: key);

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  double _rating = 3.0; // Default rating
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSubmitting = false;
  
  final Map<double, String> _ratingDescriptions = {
    1.0: 'ضعيف',
    2.0: 'مقبول',
    3.0: 'جيد',
    4.0: 'جيد جداً',
    5.0: 'ممتاز',
  };
  
  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }
  
  Future<void> _submitRating() async {
    if (_isSubmitting) return;
    
    setState(() {
      _isSubmitting = true;
    });
    
    try {
      // First, call the callback to update the engineer's overall rating
      await widget.onRatingSubmitted(_rating);
      
      // Then, save the detailed rating information to Firestore
      await FirebaseFirestore.instance.collection('ratings').add({
        'consultationId': widget.consultationId,
        'engineerId': widget.engineerId,
        'rating': _rating,
        'feedback': _feedbackController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      
      // Also update the consultation document to include the rating
      await FirebaseFirestore.instance
          .collection('consultations')
          .doc(widget.consultationId)
          .update({
            'rating': _rating,
            'ratingFeedback': _feedbackController.text.trim(),
          });
      
      // Close the dialog
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      // Show error if something went wrong
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل في حفظ التقييم: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      // Prevent closing by back button or tapping outside
      onWillPop: () async => false,
      child: AlertDialog(
        title: const Text(
          'تقييم المهندس الزراعي',
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'يرجى تقييم المهندس الزراعي بناءً على تجربتك خلال هذه الاستشارة.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              
              // Rating Display
              Text(
                '${_rating.toInt()}',
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
              Text(
                _ratingDescriptions[_rating] ?? '',
                style: const TextStyle(
                  fontSize: 16,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 16),
              
              // Star Rating
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starValue = index + 1.0;
                  return IconButton(
                    icon: Icon(
                      _rating >= starValue ? Icons.star : Icons.star_border,
                      color: _rating >= starValue
                          ? Colors.amber
                          : Colors.grey,
                      size: 32,
                    ),
                    onPressed: () {
                      setState(() {
                        _rating = starValue;
                      });
                    },
                  );
                }),
              ),
              
              const SizedBox(height: 16),
              
              // Feedback Text Field
              TextField(
                controller: _feedbackController,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات إضافية (اختياري)',
                  hintText: 'أخبرنا بتجربتك مع هذا المهندس',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                textAlign: TextAlign.right,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSubmitting 
                ? null 
                : _submitRating,
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.primaryColor,
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: PlantLoadingIndicator(),
                  )
                : const Text('إرسال التقييم'),
          ),
        ],
      ),
    );
  }
}