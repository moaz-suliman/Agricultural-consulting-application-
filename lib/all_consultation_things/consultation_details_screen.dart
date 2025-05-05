import 'dart:async';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/consultatoin_chat_screen.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/firebase_service.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_loader.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/consultation_status_badge.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/date_time_picker.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/error_view.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/rejection_reason_dialog.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:intl/intl.dart';

class ConsultationDetailsScreen extends StatefulWidget {
  final String consultationId;

  const ConsultationDetailsScreen({
    Key? key,
    required this.consultationId,
  }) : super(key: key);

  @override
  State<ConsultationDetailsScreen> createState() => _ConsultationDetailsScreenState();
}

class _ConsultationDetailsScreenState extends State<ConsultationDetailsScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  
  bool _isLoading = true;
  bool _isProcessing = false;
  bool _isError = false;
  String _errorMessage = '';
  String _userRole = '';
  ConsultationModel? _consultation;
  
  // For editing title and description
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  bool _isEditing = false;
  
  @override
  void initState() {
    super.initState();
    _loadData();
  }
  
  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
  
  Future<void> _loadData() async {
    try {
      setState(() {
        _isLoading = true;
        _isError = false;
      });
      
      // Get user role - use getUserRole instead of getUserType
      final userRole = await _firebaseService.getUserRole();
      _userRole = userRole;
      
      // Get consultation details
      final consultation = await _firebaseService.getConsultation(widget.consultationId);
      _consultation = consultation;
      
      // Initialize controllers
      _titleController.text = consultation.title;
      _descriptionController.text = consultation.description;
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isError = true;
        _errorMessage = e.toString();
      });
    }
  }
  
  // Check if the farmer can edit this consultation
  bool get _canEdit {
    if (_consultation == null || _userRole != 'farmer') return false;
    return _consultation!.status == ConsultationModel.STATUS_PENDING;
  }
  
  // Check if this is a completed consultation
  bool get _isCompleted {
    if (_consultation == null) return false;
    return _consultation!.status == ConsultationModel.STATUS_COMPLETED;
  }
  
  // Check if this is a rejected consultation
  bool get _isRejected {
    if (_consultation == null) return false;
    return _consultation!.status == ConsultationModel.STATUS_REJECTED;
  }
  
  // Handle updating consultation data
  Future<void> _updateConsultationData() async {
    if (_consultation == null) return;
    
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    // Validate inputs
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('عنوان الاستشارة مطلوب'),
          backgroundColor: errorColor,
        ),
      );
      return;
    }
    
    if (_descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('وصف الاستشارة مطلوب'),
          backgroundColor: errorColor,
        ),
      );
      return;
    }
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      // Update consultation model
      _consultation!.title = _titleController.text.trim();
      _consultation!.description = _descriptionController.text.trim();
      _consultation!.updatedAt = DateTime.now();
      
      // Save to Firestore
      await _firebaseService.updateConsultation(_consultation!);
      
      // Exit editing mode
      setState(() {
        _isEditing = false;
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تحديث الاستشارة بنجاح'),
          backgroundColor: successColor,
        ),
      );
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في تحديث الاستشارة: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }
  
  Future<void> _updateConsultationStatus(String status) async {
    if (_consultation == null) return;
    
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      // Special handling for rejection to collect a reason
      if (status == ConsultationModel.STATUS_REJECTED) {
        // Show the rejection reason dialog
        final rejectionReason = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return RejectionReasonDialog(
              onSubmitRejection: (reason) {
                Navigator.pop(context, reason);
              },
              isDarkMode: isDarkMode,
              primaryColor: primaryColor,
            );
          }
        );
        
        // If user cancelled or provided no reason, abort rejection
        if (rejectionReason == null || rejectionReason.trim().isEmpty) {
          setState(() {
            _isProcessing = false;
          });
          return;
        }
        
        // Update with the rejection reason
        await _firebaseService.updateConsultationStatusWithReason(
          _consultation!.id, 
          status, 
          rejectionReason
        );
      } else {
        // Normal update for other status changes
        await _firebaseService.updateConsultationStatus(_consultation!.id, status);
      }
      
      // Refresh consultation data
      await _loadData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == ConsultationModel.STATUS_IN_PROGRESS
                ? 'تم قبول الاستشارة بنجاح'
                : 'تم رفض الاستشارة بنجاح',
          ),
          backgroundColor: status == ConsultationModel.STATUS_IN_PROGRESS
              ? successColor
              : errorColor,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في تحديث حالة الاستشارة: $e'),
          backgroundColor: errorColor,
        ),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }
  
  Future<void> _updateDateTime(DateTime dateTime) async {
    if (_consultation == null) return;
    
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      await _firebaseService.updateConsultationDateTime(_consultation!.id, dateTime);
      
      // Refresh consultation data
      await _loadData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تحديث موعد الاستشارة بنجاح'),
          backgroundColor: successColor,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في تحديث موعد الاستشارة: $e'),
          backgroundColor: errorColor,
        ),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }
  
  Future<void> _deleteConsultation() async {
    if (_consultation == null) return;
    
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    final backgroundColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    // Check if the consultation can be deleted (only pending consultations)
    if (_consultation!.status != ConsultationModel.STATUS_PENDING) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('لا يمكن حذف الاستشارة بعد قبولها من قبل المهندس'),
          backgroundColor: errorColor,
        ),
      );
      return;
    }
    
    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: backgroundColor,
          title: Text(
            'تأكيد الحذف',
            style: TextStyle(color: textColor),
          ),
          content: Text(
            'هل أنت متأكد من حذف هذه الاستشارة؟',
            style: TextStyle(color: textColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'إلغاء',
                style: TextStyle(color: isDarkMode ? Colors.grey[400] : Colors.grey[700]),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: errorColor,
              ),
              child: Text('حذف'),
            ),
          ],
        );
      },
    );
    
    if (confirm != true) return;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      await _firebaseService.deleteConsultation(_consultation!.id);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حذف الاستشارة بنجاح'),
          backgroundColor: successColor,
        ),
      );
      
      // Navigate back with result
      Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في حذف الاستشارة: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
  }
  
  void _navigateToChat() {
    if (_consultation == null) return;
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultationChatScreen(
          consultationId: _consultation!.id,
        ),
      ),
    ).then((value) {
      if (value == true) {
        // Refresh if chat is completed
        _loadData();
      }
    });
  }
  
  void _viewChatHistory() {
    if (_consultation == null) return;
    
    // Navigate to chat screen in view mode
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultationChatScreen(
          consultationId: _consultation!.id,
          viewMode: true, // This will put the chat screen in read-only mode
        ),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    final cardColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 2,
        title: const Text('تفاصيل الاستشارة'),
        actions: [
          // Edit button for farmers with pending consultations
          if (_canEdit && !_isEditing)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
              tooltip: 'تعديل الاستشارة',
            ),
          // Delete button for farmers with pending consultations
          if (_canEdit && !_isEditing)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _isProcessing ? null : _deleteConsultation,
              tooltip: 'حذف الاستشارة',
            ),
          // Save button during editing mode
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _isProcessing ? null : _updateConsultationData,
              tooltip: 'حفظ التغييرات',
            ),
          // Cancel editing button
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _isProcessing ? null : () {
                setState(() {
                  _isEditing = false;
                  // Reset controllers to original values
                  _titleController.text = _consultation!.title;
                  _descriptionController.text = _consultation!.description;
                });
              },
              tooltip: 'إلغاء التعديل',
            ),
        ],
      ),
      body: _buildBody(isDarkMode, primaryColor, cardColor, textColor, errorColor, successColor),
      bottomNavigationBar: _buildBottomBar(isDarkMode, primaryColor, errorColor, successColor),
    );
  }

  Widget _buildBody(
    bool isDarkMode, 
    Color primaryColor, 
    Color? cardColor, 
    Color textColor, 
    Color errorColor, 
    Color successColor
  ) {
    if (_isLoading) {
      return AppLoader(
        message: 'جاري تحميل تفاصيل الاستشارة...',
        color: primaryColor,
      );
    }
    
    if (_isError) {
      return ErrorView(
        message: _errorMessage,
        onRetry: _loadData,
        buttonColor: primaryColor,
        textColor: textColor,
      );
    }
    
    if (_consultation == null) {
      return ErrorView(
        message: 'لم يتم العثور على بيانات الاستشارة',
        textColor: textColor,
        buttonColor: primaryColor,
      );
    }
    
    // Format date and time
    final dateFormat = DateFormat('yyyy/MM/dd', 'ar');
    final timeFormat = DateFormat('hh:mm a', 'ar');
    
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Consultation Image
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  _consultation!.imageUrl,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      height: 200,
                      width: double.infinity,
                      color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                      alignment: Alignment.center,
                      child: CircularProgressIndicator(
                        color: primaryColor,
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 200,
                      width: double.infinity,
                      color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.error_outline,
                        color: errorColor,
                        size: 48,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              
              // Title and Status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: _isEditing
                        ? TextFormField(
                            controller: _titleController,
                            decoration: InputDecoration(
                              labelText: 'عنوان الاستشارة',
                              hintText: 'أدخل عنوان الاستشارة',
                              labelStyle: TextStyle(color: primaryColor),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: primaryColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: isDarkMode ? Colors.grey[600]! : Colors.grey[300]!,
                                ),
                              ),
                            ),
                            style: TextStyle(color: textColor),
                            maxLines: 1,
                          )
                        : Text(
                            _consultation!.title,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  ConsultationStatusBadge(status: _consultation!.status),
                ],
              ),
              const SizedBox(height: 16),
              
              // Date and Time
              Card(
                margin: EdgeInsets.zero,
                color: cardColor,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 20, color: primaryColor),
                          const SizedBox(width: 8),
                          Text(
                            'التاريخ: ${dateFormat.format(_consultation!.dateTime)}',
                            style: TextStyle(
                              fontSize: 16,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.access_time, size: 20, color: primaryColor),
                          const SizedBox(width: 8),
                          Text(
                            'الوقت: ${timeFormat.format(_consultation!.dateTime)}',
                            style: TextStyle(
                              fontSize: 16,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      
                      // Edit Date Time for farmer
                      if (_canEdit && 
                          !_consultation!.isDateTimeEdited && 
                          !_isEditing) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _isProcessing
                              ? null
                              : () async {
                                  final initialDateTime = _consultation!.dateTime;
                                  final newDateTime = await showDialog<DateTime>(
                                    context: context,
                                    builder: (context) {
                                      DateTime selectedDate = initialDateTime;
                                      return AlertDialog(
                                        backgroundColor: cardColor,
                                        title: Text(
                                          'تعديل الموعد',
                                          style: TextStyle(color: textColor),
                                        ),
                                        content: SizedBox(
                                          width: double.maxFinite,
                                          child: DateTimePicker(
                                            initialDateTime: initialDateTime,
                                            onDateTimeSelected: (dateTime) {
                                              selectedDate = dateTime;
                                            },
                                            primaryColor: primaryColor,
                                            isDarkMode: isDarkMode,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: Text(
                                              'إلغاء',
                                              style: TextStyle(
                                                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                                              ),
                                            ),
                                          ),
                                          ElevatedButton(
                                            onPressed: () => Navigator.pop(context, selectedDate),
                                            child: const Text('تعديل'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: primaryColor,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                  
                                  if (newDateTime != null) {
                                    await _updateDateTime(newDateTime);
                                    }
                                },
                          icon: const Icon(Icons.edit),
                          label: const Text('تعديل الموعد'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // User Information
              Card(
                margin: EdgeInsets.zero,
                color: cardColor,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userRole == 'farmer'
                            ? 'معلومات المهندس الزراعي'
                            : 'معلومات المزارع',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.person, size: 20, color: primaryColor),
                          const SizedBox(width: 8),
                          Text(
                            _userRole == 'farmer'
                                ? 'الاسم: ${_consultation!.engineerName}'
                                : 'الاسم: ${_consultation!.farmerName}',
                            style: TextStyle(
                              fontSize: 16,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Description
              Card(
                margin: EdgeInsets.zero,
                color: cardColor,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'وصف الاستشارة',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _isEditing
                          ? TextFormField(
                              controller: _descriptionController,
                              decoration: InputDecoration(
                                labelText: 'وصف الاستشارة',
                                hintText: 'أدخل تفاصيل المشكلة أو الاستشارة',
                                alignLabelWithHint: true,
                                labelStyle: TextStyle(color: primaryColor),
                                focusedBorder: OutlineInputBorder(
                                  borderSide: BorderSide(color: primaryColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(
                                    color: isDarkMode ? Colors.grey[600]! : Colors.grey[300]!,
                                  ),
                                ),
                              ),
                              style: TextStyle(color: textColor),
                              maxLines: 5,
                            )
                          : Text(
                              _consultation!.description,
                              style: TextStyle(
                                fontSize: 16,
                                color: textColor,
                              ),
                            ),
                    ],
                  ),
                ),
              ),
              
              // Rejection Reason Card (only shown if consultation is rejected)
              if (_consultation!.status == ConsultationModel.STATUS_REJECTED && 
                  _consultation!.rejectionReason != null && 
                  _consultation!.rejectionReason!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  color: isDarkMode ? Colors.red.withOpacity(0.15) : Colors.red.withOpacity(0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: errorColor.withOpacity(0.3)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: errorColor,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'سبب رفض الاستشارة',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: errorColor,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          _consultation!.rejectionReason!,
                          style: TextStyle(
                            color: isDarkMode ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              
              // Rating Info Card (only shown if consultation is completed and has a rating)
              if (_consultation!.status == ConsultationModel.STATUS_COMPLETED && 
                  _consultation!.rating != null) ...[
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  color: isDarkMode ? Colors.green.withOpacity(0.15) : Colors.green.withOpacity(0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: successColor.withOpacity(0.3)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.star,
                              color: Colors.amber,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'تقييم الاستشارة',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: successColor,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Row(
                          children: [
                            ...List.generate(5, (index) {
                              return Icon(
                                index < (_consultation!.rating!.round()) 
                                    ? Icons.star 
                                    : Icons.star_border,
                                color: Colors.amber,
                                size: 18,
                              );
                            }),
                            SizedBox(width: 8),
                            Text(
                              '${_consultation!.rating!}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        if (_consultation!.ratingFeedback != null && 
                            _consultation!.ratingFeedback!.isNotEmpty) ...[
                          SizedBox(height: 8),
                          Text(
                            'ملاحظات التقييم:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            _consultation!.ratingFeedback!,
                            style: TextStyle(
                              color: isDarkMode ? Colors.white70 : Colors.grey[700],
                              fontStyle: FontStyle.italic,
                            ),
                          ),SizedBox(height: 4),
                          Text(
                            _consultation!.ratingFeedback!,
                            style: TextStyle(
                              color: isDarkMode ? Colors.white70 : Colors.grey[700],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              
              // View Chat History Button for completed consultations ONLY - not for rejected ones
              if (_consultation!.status == ConsultationModel.STATUS_COMPLETED) ...[
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _viewChatHistory,
                    icon: const Icon(Icons.chat),
                    label: const Text('عرض سجل المحادثة'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: isDarkMode ? 2 : 3,
                    ),
                  ),
                ),
              ],
              
              // Add some space at the bottom for the bottom bar
              const SizedBox(height: 80),
            ],
          ),
        ),
        
        // Loading Overlay
        if (_isProcessing)
          Container(
            color: Colors.black.withOpacity(0.3),
            child: Center(
              child: PlantLoadingIndicator(),
            ),
          ),
      ],
    );
  }
  
  Widget? _buildBottomBar(
    bool isDarkMode, 
    Color primaryColor,
    Color errorColor,
    Color successColor
  ) {
    if (_isLoading || _consultation == null || _isEditing) {
      return null;
    }
    
    // للمهندس - عرض أزرار القبول/الرفض
    if (_userRole == 'agricultural_engineer' && _consultation!.status == ConsultationModel.STATUS_PENDING) {
      return BottomAppBar(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        elevation: 8,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isProcessing
                      ? null
                      : () => _updateConsultationStatus(ConsultationModel.STATUS_REJECTED),
                  icon: const Icon(Icons.close),
                  label: const Text('رفض الاستشارة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: errorColor,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: errorColor.withOpacity(0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: isDarkMode ? 2 : 4,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isProcessing
                      ? null
                      : () => _updateConsultationStatus(ConsultationModel.STATUS_IN_PROGRESS),
                  icon: const Icon(Icons.check),
                  label: const Text('قبول الاستشارة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: successColor,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: successColor.withOpacity(0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: isDarkMode ? 2 : 4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    // للمزارع - عرض زر التقييم عندما تكون الاستشارة مكتملة ولم يتم تقييمها بعد
    if (_userRole == 'farmer' && 
        _consultation!.status == ConsultationModel.STATUS_COMPLETED &&
        _consultation!.rating == null) {
      return BottomAppBar(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        elevation: 8,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ElevatedButton.icon(
            onPressed: _isProcessing ? null : _showRatingDialog,
            icon: const Icon(Icons.star),
            label: const Text('تقييم المهندس الزراعي'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              backgroundColor: Colors.amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: isDarkMode ? 2 : 4,
            ),
          ),
        ),
      );
    }
    
    // للكليهما عندما تكون الاستشارة قيد التنفيذ - عرض زر المحادثة
    if (_consultation!.status == ConsultationModel.STATUS_IN_PROGRESS) {
      return BottomAppBar(
        color: isDarkMode ? Colors.grey[850] : Colors.white,
        elevation: 8,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ElevatedButton.icon(
            onPressed: _navigateToChat,
            icon: const Icon(Icons.chat),
            label: const Text('الذهاب إلى المحادثة'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: isDarkMode ? 2 : 4,
            ),
          ),
        ),
      );
    }
    
    return null;
  }

  // طريقة لإظهار نافذة التقييم
  Future<void> _showRatingDialog() async {
    if (_consultation == null) return;
    
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[850] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    
    // عدم عرض التقييم إذا كان المستخدم الحالي ليس المزارع
    if (_userRole != 'farmer') return;
    
    // عدم عرض التقييم إذا لم تكن الاستشارة مكتملة
    if (_consultation!.status != ConsultationModel.STATUS_COMPLETED) return;
    
    // عدم عرض التقييم إذا كان المزارع قد قيّم المهندس بالفعل
    if (_consultation!.rating != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('لقد قمت بتقييم هذه الاستشارة بالفعل'),
          backgroundColor: primaryColor,
        ),
      );
      return;
    }
    
    double rating = 0;
    String feedback = '';
    
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return AlertDialog(
              backgroundColor: backgroundColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'تقييم المهندس الزراعي',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              content: SingleChildScrollView(
                child: ListBody(
                  children: <Widget>[
                    Text(
                      'كيف تقيم تجربتك مع المهندس ${_consultation!.engineerName} في هذه الاستشارة؟',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        return IconButton(
                          icon: Icon(
                            index < rating ? Icons.star : Icons.star_border,
                            color: Colors.amber,
                            size: 36,
                          ),
                          onPressed: () {
                            setState(() {
                              rating = index + 1;
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _getRatingText(rating),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _getRatingColor(rating),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'اكتب ملاحظاتك (اختياري)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[600]! : Colors.grey[300]!,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[600]! : Colors.grey[300]!,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                        contentPadding: EdgeInsets.all(12),
                        hintStyle: TextStyle(
                          color: isDarkMode ? Colors.grey[400] : Colors.grey[500],
                        ),
                      ),
                      style: TextStyle(color: textColor),
                      maxLines: 3,
                      onChanged: (value) {
                        feedback = value;
                      },
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'إلغاء',
                    style: TextStyle(
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: rating == 0
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          _submitRating(rating, feedback);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    disabledBackgroundColor: primaryColor.withOpacity(0.5),
                  ),
                  child: Text('إرسال التقييم'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // طريقة مساعدة للحصول على نص وصفي للتقييم
  String _getRatingText(double rating) {
    if (rating == 0) return 'برجاء تحديد التقييم';
    if (rating == 1) return 'سيء';
    if (rating == 2) return 'ضعيف';
    if (rating == 3) return 'متوسط';
    if (rating == 4) return 'جيد';
    return 'ممتاز';
  }

  // طريقة مساعدة للحصول على لون التقييم
  Color _getRatingColor(double rating) {
    if (rating == 0) return Colors.grey;
    if (rating == 1) return Colors.red;
    if (rating == 2) return Colors.orange;
    if (rating == 3) return Colors.amber;
    if (rating == 4) return Colors.lightGreen;
    return Colors.green;
  }

  // طريقة لتقديم التقييم
  Future<void> _submitRating(double rating, String feedback) async {
    if (_consultation == null) return;
    
    // Get theme variables
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      // تحديث التقييم في نموذج الاستشارة
      _consultation!.rating = rating;
      _consultation!.ratingFeedback = feedback;
      _consultation!.updatedAt = DateTime.now();
      
      // حفظ التقييم في Firestore
      await _firebaseService.updateConsultation(_consultation!);
      
      // تقييم المهندس (تحديث متوسط التقييم الخاص به)
      await _firebaseService.rateEngineer(_consultation!.engineerId, rating, feedback);
      
      // إعادة تحميل البيانات
      await _loadData();
      
      // إظهار رسالة نجاح
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم إرسال التقييم بنجاح'),
          backgroundColor: successColor,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في إرسال التقييم: $e'),
          backgroundColor: errorColor,
        ),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }
}