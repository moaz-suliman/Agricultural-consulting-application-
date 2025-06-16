import 'dart:io';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/firebase_service.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/image_service.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/searchable_dropdown.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_loader.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/date_time_picker.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';

class CreateConsultationScreen extends StatefulWidget {
  const CreateConsultationScreen({Key? key}) : super(key: key);

  @override
  State<CreateConsultationScreen> createState() => _CreateConsultationScreenState();
}

class _CreateConsultationScreenState extends State<CreateConsultationScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  
  DateTime _selectedDateTime = DateTime.now().add(const Duration(days: 1));
  File? _selectedImage;
  String? _selectedEngineerId;
  
  bool _isLoading = false;
  bool _isLoadingEngineers = true;
  List<Map<String, dynamic>> _engineers = [];
  Map<String, dynamic>? _userData;
  
  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadEngineers();
  }
  
  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
  
  Future<void> _loadUserData() async {
    try {
      final userData = await _firebaseService.getUserData();
      setState(() {
        _userData = userData;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في تحميل بيانات المستخدم: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  Future<void> _loadEngineers() async {
    try {
      setState(() {
        _isLoadingEngineers = true;
      });
      
      final engineers = await _firebaseService.getAllEngineers();
      
      setState(() {
        _engineers = engineers;
        _isLoadingEngineers = false;
        
        // Set default engineer if available
        if (engineers.isNotEmpty) {
          _selectedEngineerId = engineers[0]['id'];
        }
      });
    } catch (e) {
      setState(() {
        _isLoadingEngineers = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في تحميل قائمة المهندسين: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  Future<void> _pickImage() async {
    final image = await ImageService.pickImage();
    if (image != null) {
      setState(() {
        _selectedImage = image;
      });
    }
  }
  
  Future<void> _captureImage() async {
    final image = await ImageService.captureImage();
    if (image != null) {
      setState(() {
        _selectedImage = image;
      });
    }
  }
  
  Future<void> _submitForm() async {
    // Get theme variables
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final errorColor = Colors.red;
    final successColor = Colors.green;
    
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    
    // Removed the required image validation - now optional
    
    if (_selectedEngineerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('يرجى اختيار مهندس زراعي'),
          backgroundColor: errorColor,
        ),
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Upload image only if selected (now optional)
      String? imageUrl;
      if (_selectedImage != null) {
        imageUrl = await ImageService.uploadImageToImgBB(_selectedImage!);
        
        if (imageUrl == null) {
          throw 'فشل في رفع الصورة';
        }
      }
      
      // Get engineer data
      final engineerData = await _firebaseService.getEngineerData(_selectedEngineerId!);
      
      // Create consultation object
      final consultation = ConsultationModel(
        id: '',
        title: _titleController.text,
        description: _descriptionController.text,
        imageUrl: imageUrl ?? '', // Use empty string if no image
        dateTime: _selectedDateTime,
        farmerId: _firebaseService.currentUser!.uid,
        farmerName: _userData?['username'] ?? 'مزارع',
        engineerId: _selectedEngineerId!,
        engineerName: engineerData['username'] ?? 'مهندس زراعي',
        status: ConsultationModel.STATUS_PENDING,
        isDateTimeEdited: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      
      // Save to Firestore
      await _firebaseService.createConsultation(consultation);
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم إنشاء الاستشارة بنجاح'),
          backgroundColor: successColor,
        ),
      );
      
      // Close screen
      Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل في إنشاء الاستشارة: $e'),
          backgroundColor: errorColor,
        ),
      );
    }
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
    final accentColor = primaryColor.withOpacity(0.8);
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 2,
        title: const Text('إنشاء استشارة جديدة'),
      ),
      body: _isLoading
          ? AppLoader(
              message: 'جاري إنشاء الاستشارة...',
              color: primaryColor,
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'عنوان الاستشارة',
                        hintText: 'أدخل عنوان الاستشارة',
                        prefixIcon: Icon(Icons.title, color: primaryColor),
                        labelStyle: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black87),
                        hintStyle: TextStyle(color: isDarkMode ? Colors.white30 : Colors.black38),
                        fillColor: isDarkMode ? Colors.grey[800] : Colors.white,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                      style: TextStyle(color: textColor),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'يرجى إدخال عنوان الاستشارة';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    
                    // Description
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: 'وصف الاستشارة',
                        hintText: 'أدخل تفاصيل المشكلة أو الاستشارة',
                        prefixIcon: Icon(Icons.description, color: primaryColor),
                        alignLabelWithHint: true,
                        labelStyle: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black87),
                        hintStyle: TextStyle(color: isDarkMode ? Colors.white30 : Colors.black38),
                        fillColor: isDarkMode ? Colors.grey[800] : Colors.white,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                      style: TextStyle(color: textColor),
                      maxLines: 5,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'يرجى إدخال وصف الاستشارة';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    
                    // Date Time Picker
                    DateTimePicker(
                      initialDateTime: _selectedDateTime,
                      onDateTimeSelected: (dateTime) {
                        setState(() {
                          _selectedDateTime = dateTime;
                        });
                      },
                      labelText: 'موعد الاستشارة',
                      primaryColor: primaryColor,
                      isDarkMode: isDarkMode,
                    ),
                    const SizedBox(height: 24),
                    
                    // Engineer Selection with Simple Search
                    _isLoadingEngineers
                        ? Center(
                            child: PlantLoadingIndicator(),
                          )
                        : _engineers.isEmpty
                            ? Text(
                                'لا يوجد مهندسين زراعيين متاحين',
                                style: TextStyle(color: textColor),
                              )
                            : SimpleSearchableDropdown(
                                items: _engineers,
                                value: _selectedEngineerId,
                                onChanged: (value) {
                                  setState(() {
                                    _selectedEngineerId = value;
                                  });
                                },
                                labelText: 'اختر المهندس الزراعي',
                                hintText: 'اختر مهندس زراعي',
                                displayKey: 'username',
                                valueKey: 'id',
                                errorText: 'يرجى اختيار مهندس زراعي',
                                primaryColor: primaryColor,
                                backgroundColor: isDarkMode ? Colors.grey[800] : Colors.white,
                                textColor: textColor,
                                borderColor: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                              ),
                    const SizedBox(height: 24),
                    
                    // Image Selection (now optional)
                    Text(
                      'صورة الاستشارة (اختياري)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    
                    if (_selectedImage != null)
                      Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: isDarkMode 
                                      ? Colors.black.withOpacity(0.3) 
                                      : Colors.grey.withOpacity(0.3),
                                  blurRadius: 5,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                _selectedImage!,
                                height: 200,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedImage = null;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: isDarkMode ? Colors.grey[800] : Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 3,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  Icons.close,
                                  color: errorColor,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: isDarkMode ? Colors.grey[800] : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        padding: EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Icon(
                              Icons.image_outlined,
                              size: 48,
                              color: isDarkMode ? Colors.grey[500] : Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'لا توجد صورة مختارة',
                              style: TextStyle(
                                color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _pickImage,
                                    icon: const Icon(Icons.photo_library),
                                    label: const Text('اختر صورة'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryColor,
                                      foregroundColor: Colors.white,
                                      padding: EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      elevation: isDarkMode ? 2 : 4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _captureImage,
                                    icon: const Icon(Icons.camera_alt),
                                    label: const Text('التقط صورة'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: accentColor,
                                      foregroundColor: Colors.white,
                                      padding: EdgeInsets.symmetric(vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      elevation: isDarkMode ? 2 : 4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 32),
                    
                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _submitForm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: isDarkMode ? 2 : 4,
                        ),
                        child: const Text(
                          'إنشاء الاستشارة',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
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