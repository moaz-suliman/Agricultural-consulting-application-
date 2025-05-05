import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:country_picker/country_picker.dart'; // Add this package

class ProfileSetting extends StatefulWidget {
  final Map<String, dynamic> userData;
  
  const ProfileSetting({Key? key, required this.userData}) : super(key: key);

  @override
  _ProfileSettingState createState() => _ProfileSettingState();
}

class _ProfileSettingState extends State<ProfileSetting> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();
  
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _interestsController = TextEditingController();
  
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isFormDirty = false;
  String? _profileImageUrl;
  File? _imageFile;
  User? _currentUser;
  Map<String, dynamic> _userData = {};
  Map<String, dynamic> _originalData = {};
  String _userType = 'farmer';
  
  // For country selector
  Country _selectedCountry = Country(
    phoneCode: '40',
    countryCode: 'RO',
    e164Sc: 0,
    geographic: true,
    level: 1,
    name: 'Romania',
    example: '712 345 678',
    displayName: 'Romania (RO)',
    displayNameNoCountryCode: 'Romania',
    e164Key: '40-RO-0',
  );

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _setupTextFieldListeners();
  }

  void _setupTextFieldListeners() {
    _usernameController.addListener(_checkFormChanged);
    _phoneController.addListener(_checkFormChanged);
    _locationController.addListener(_checkFormChanged);
    _bioController.addListener(_checkFormChanged);
    _interestsController.addListener(_checkFormChanged);
  }

  void _checkFormChanged() {
    final isChanged = 
      _usernameController.text != _originalData['username'] ||
      _phoneController.text != _originalData['phone'] ||
      _locationController.text != _originalData['location'] ||
      _bioController.text != _originalData['bio'] ||
      _interestsController.text != _originalData['interests'] ||
      _imageFile != null;
      
    if (isChanged != _isFormDirty) {
      setState(() {
        _isFormDirty = isChanged;
      });
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _interestsController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      _currentUser = _auth.currentUser;
      
      if (_currentUser != null) {
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(_currentUser!.uid)
            .get();
            
        if (userDoc.exists) {
          setState(() {
            _userData = userDoc.data() as Map<String, dynamic>;
            
            // Handle various possible field names from signup
            _usernameController.text = _userData['username'] ?? _userData['name'] ?? _userData['displayName'] ?? '';
            _bioController.text = _userData['bio'] ?? '';
            
            // Extract phone number without country code if possible
            String phoneNumber = _userData['phone'] ?? _userData['phoneNumber'] ?? '';
            if (phoneNumber.startsWith('+')) {
              // Try to determine country code from the phone number
              String countryCode = '';
              String nationalNumber = phoneNumber;
              
              // Common country codes from longest to shortest to avoid partial matches
              List<String> commonCodes = ['+1', '+7', '+20', '+27', '+30', '+31', '+32', '+33', '+34', '+36', '+39', '+40', '+41', '+43', '+44', '+45', '+46', '+47', '+48', '+49', '+51', '+52', '+53', '+54', '+55', '+56', '+57', '+58', '+60', '+61', '+62', '+63', '+64', '+65', '+66', '+81', '+82', '+84', '+86', '+90', '+91', '+92', '+93', '+94', '+95', '+98', '+212', '+213', '+216', '+218', '+221', '+222', '+223', '+224', '+225', '+226', '+227', '+228', '+229', '+230', '+231', '+232', '+233', '+234', '+235', '+236', '+237', '+238', '+239', '+240', '+241', '+242', '+243', '+244', '+245', '+246', '+247', '+248', '+249', '+250', '+251', '+252', '+253', '+254', '+255', '+256', '+257', '+258', '+260', '+261', '+262', '+263', '+264', '+265', '+266', '+267', '+268', '+269', '+290', '+291', '+297', '+298', '+299', '+350', '+351', '+352', '+353', '+354', '+355', '+356', '+357', '+358', '+359', '+370', '+371', '+372', '+373', '+374', '+375', '+376', '+377', '+378', '+379', '+380', '+381', '+382', '+383', '+385', '+386', '+387', '+388', '+389', '+420', '+421', '+423', '+500', '+501', '+502', '+503', '+504', '+505', '+506', '+507', '+508', '+509', '+590', '+591', '+592', '+593', '+594', '+595', '+596', '+597', '+598', '+599', '+670', '+672', '+673', '+674', '+675', '+676', '+677', '+678', '+679', '+680', '+681', '+682', '+683', '+685', '+686', '+687', '+688', '+689', '+690', '+691', '+692', '+853', '+855', '+856', '+870', '+880', '+886', '+960', '+961', '+962', '+963', '+964', '+965', '+966', '+967', '+968', '+970', '+971', '+972', '+973', '+974', '+975', '+976', '+977', '+992', '+993', '+994', '+995', '+996', '+998'];
              
              for (String code in commonCodes) {
                if (phoneNumber.startsWith(code)) {
                  countryCode = code;
                  nationalNumber = phoneNumber.substring(code.length);
                  
                  // Try to find the country by phone code
                  String codeWithoutPlus = code.substring(1); // Remove the + symbol
                  try {
                    _selectedCountry = CountryService().findByPhoneCode(codeWithoutPlus)!;
                  } catch (e) {
                    // Fallback if country not found
                  }
                  break;
                }
              }
              
              // Remove any leading spaces from the national number
              nationalNumber = nationalNumber.trimLeft();
              _phoneController.text = nationalNumber;
            } else {
              _phoneController.text = phoneNumber;
            }
            
            _locationController.text = _userData['location'] ?? '';
            _interestsController.text = _userData['interests'] ?? '';
            _profileImageUrl = _userData['profileImageUrl'];
            _userType = _userData['userType'] ?? 'farmer';
            
            // Store original data for form change detection
            _originalData = {
              'username': _usernameController.text,
              'phone': _phoneController.text,
              'location': _locationController.text,
              'bio': _bioController.text,
              'interests': _interestsController.text,
            };
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تحميل الملف الشخصي: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      
      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
          _isFormDirty = true;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء اختيار الصورة: $e')),
      );
    }
  }

  Future<String?> _uploadImageToImgBB(File imageFile) async {
    try {
      final uri = Uri.parse('https://api.imgbb.com/1/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['key'] = 'b2bd3e6640345175405d92f6162ef07c'
        ..files.add(await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
        ));
      
      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final jsonData = json.decode(responseData);
      
      if (response.statusCode == 200 && jsonData['success'] == true) {
        return jsonData['data']['url'];
      } else {
        throw Exception('فشل رفع الصورة: ${jsonData['error']['message']}');
      }
    } catch (e) {
      throw Exception('حدث خطأ أثناء رفع الصورة: $e');
    }
  }

  void _showLoadingOverlay(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlantLoadingIndicator(),
                SizedBox(width: 20),
                Text(message),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    
    _showLoadingOverlay(context, 'جاري حفظ التغييرات...');
    
    try {
      String? imageUrl = _profileImageUrl;
      
      // Upload new image if selected
      if (_imageFile != null) {
        imageUrl = await _uploadImageToImgBB(_imageFile!);
      }
      
      // Format phone number with country code
      String formattedPhone = _phoneController.text.trim();
      if (formattedPhone.isNotEmpty && !formattedPhone.startsWith('+')) {
        formattedPhone = '+${_selectedCountry.phoneCode}${formattedPhone}';
      }
      
      // Update Firestore with consistent field names
      if (_currentUser != null) {
        await _firestore.collection('users').doc(_currentUser!.uid).update({
          'username': _usernameController.text.trim(),
          'displayName': _usernameController.text.trim(),
          'bio': _bioController.text.trim(),
          'phone': formattedPhone,
          'location': _locationController.text.trim(),
          'interests': _interestsController.text.trim(),
          'profileImageUrl': imageUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        
        // Update Firebase Auth display name
        await _currentUser!.updateDisplayName(_usernameController.text.trim());
        
        // Update profile photo in Firebase Auth if needed
        if (_imageFile != null && imageUrl != null) {
          await _currentUser!.updatePhotoURL(imageUrl);
        }
        
        // Update the original data to reflect the saved changes
        _originalData = {
          'username': _usernameController.text,
          'phone': _phoneController.text,
          'location': _locationController.text,
          'bio': _bioController.text,
          'interests': _interestsController.text,
        };
        
        setState(() {
          _isFormDirty = false;
          _imageFile = null;
        });
        
        // Dismiss loading overlay
        Navigator.of(context).pop();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تحديث الملف الشخصي بنجاح'),
            backgroundColor: Colors.green,
          ),
        );
        
        Navigator.pop(context);
      }
    } catch (e) {
      // Dismiss loading overlay
      Navigator.of(context).pop();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('حدث خطأ أثناء حفظ الملف الشخصي: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _resetForm() {
    setState(() {
      _usernameController.text = _originalData['username'] ?? '';
      _phoneController.text = _originalData['phone'] ?? '';
      _locationController.text = _originalData['location'] ?? '';
      _bioController.text = _originalData['bio'] ?? '';
      _interestsController.text = _originalData['interests'] ?? '';
      _imageFile = null;
      _isFormDirty = false;
    });
  }

  Future<bool> _onWillPop() async {
    if (!_isFormDirty) {
      return true;
    }
    
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('هل تريد الخروج؟'),
        content: Text('لديك تغييرات غير محفوظة. هل تريد تجاهلها والخروج؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('البقاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('الخروج'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
          ),
        ],
      ),
    ) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final inputFillColor = isDarkMode ? Colors.grey[800] : Colors.grey[100];
    final borderColor = isDarkMode ? Colors.grey[700] : Colors.grey[300];
    final hintColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
    final iconColor = isDarkMode ? Colors.grey[300] : primaryColor;
    
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text(
            'تعديل الملف الشخصي',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          elevation: 0,
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: primaryColor))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _buildProfileImagePicker(isDarkMode, primaryColor, backgroundColor),
                      SizedBox(height: 24),
                      _buildProfileForm(
                        isDarkMode, 
                        primaryColor, 
                        textColor, 
                        inputFillColor, 
                        borderColor, 
                        hintColor, 
                        iconColor
                      ),
                      SizedBox(height: 32),
                      _buildActionButtons(primaryColor),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildProfileImagePicker(bool isDarkMode, Color primaryColor, Color? backgroundColor) {
    return Center(
      child: Stack(
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey[800] : Colors.grey[200],
              shape: BoxShape.circle,
              border: Border.all(
                color: primaryColor,
                width: 3,
              ),
            ),
            child: ClipOval(
              child: _imageFile != null
                  ? Image.file(
                      _imageFile!,
                      fit: BoxFit.cover,
                    )
                  : _profileImageUrl != null && _profileImageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: _profileImageUrl!,
                          placeholder: (context, url) => CircularProgressIndicator(
                            color: primaryColor,
                            strokeWidth: 2,
                          ),
                          errorWidget: (context, url, error) => Icon(
                            Icons.person,
                            size: 60,
                            color: isDarkMode ? Colors.white70 : Colors.grey[600],
                          ),
                          fit: BoxFit.cover,
                        )
                      : Icon(
                          Icons.person,
                          size: 60,
                          color: isDarkMode ? Colors.white70 : Colors.grey[600],
                        ),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
                border: Border.all(
                  width: 3,
                  color: backgroundColor ?? (isDarkMode ? Colors.grey[800]! : Colors.white),
                ),
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.camera_alt,
                  size: 20,
                  color: Colors.white,
                ),
                onPressed: _pickImage,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileForm(
    bool isDarkMode, 
    Color primaryColor, 
    Color textColor, 
    Color? inputFillColor, 
    Color? borderColor, 
    Color? hintColor, 
    Color? iconColor
  ) {
    return Column(
      children: [
        // Username Field
        TextFormField(
          controller: _usernameController,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            labelText: 'الاسم',
            labelStyle: TextStyle(color: primaryColor),
            hintText: 'أدخل اسمك الكامل',
            hintStyle: TextStyle(color: hintColor),
            prefixIcon: Icon(Icons.person, color: iconColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            filled: true,
            fillColor: inputFillColor,
            // Show a clear button when there's text
            suffixIcon: _usernameController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: iconColor),
                    onPressed: () {
                      _usernameController.clear();
                    },
                  )
                : null,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'الرجاء إدخال اسمك';
            }
            return null;
          },
        ),
        SizedBox(height: 16),
        
        // Phone Number Field with Country Selector
        Container(
          decoration: BoxDecoration(
            color: inputFillColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor ?? Colors.transparent,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, top: 12),
                child: Text(
                  'رقم الهاتف',
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Row(
                children: [
                  // Country Flag Selector
                  Container(
                    margin: EdgeInsets.only(left: 12, right: 12),
                    child: InkWell(
                      onTap: () {
                        showCountryPicker(
                          context: context,
                          showPhoneCode: true,
                          countryListTheme: CountryListThemeData(
                            flagSize: 25,
                            backgroundColor: AppTheme.secondaryAccentColor,
                            textStyle: TextStyle(fontSize: 16, color: textColor),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(20.0),
                              topRight: Radius.circular(20.0),
                            ),
                            inputDecoration: InputDecoration(
                              labelText: 'بحث',
                              hintText: 'ابحث باسم البلد أو الرمز',
                              prefixIcon: const Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: primaryColor.withOpacity(0.2),
                                ),
                              ),
                            ),
                          ),
                          onSelect: (Country country) {
                            setState(() {
                              _selectedCountry = country;
                              _isFormDirty = true;
                            });
                          },
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: borderColor ?? Colors.grey.withOpacity(0.5),
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _selectedCountry.flagEmoji,
                              style: TextStyle(
                                fontSize: 20,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_drop_down,
                              color: iconColor,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      style: TextStyle(color: textColor, fontSize: 16),
                      decoration: InputDecoration(
                        hintText: _selectedCountry.example,
                        hintStyle: TextStyle(color: hintColor),
                        prefixText: '+${_selectedCountry.phoneCode} ',
                        prefixStyle: TextStyle(color: textColor, fontSize: 16),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                        suffixIcon: _phoneController.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear, color: iconColor),
                                onPressed: () {
                                  _phoneController.clear();
                                },
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints(),
                              )
                            : null,
                      ),
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9\- ]')),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                child: Text(
                  'سيتم استخدام هذا الرقم للتواصل فقط',
                  style: TextStyle(
                    color: hintColor,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        
        // Location Field
        TextFormField(
          controller: _locationController,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            labelText: 'الموقع',
            labelStyle: TextStyle(color: primaryColor),
            hintText: 'أدخل موقعك الحالي',
            hintStyle: TextStyle(color: hintColor),
            prefixIcon: Icon(Icons.location_on, color: iconColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            filled: true,
            fillColor: inputFillColor,
            // Show a clear button when there's text
            suffixIcon: _locationController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: iconColor),
                    onPressed: () {
                      _locationController.clear();
                    },
                  )
                : null,
          ),
        ),
        SizedBox(height: 16),
        
        // Bio Field
        TextFormField(
          controller: _bioController,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            labelText: 'نبذة تعريفية',
            labelStyle: TextStyle(color: primaryColor),
            hintText: 'أخبرنا عن نفسك',
            hintStyle: TextStyle(color: hintColor),
            prefixIcon: Icon(Icons.info_outline, color: iconColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            filled: true,
            fillColor: inputFillColor,
            // Show a clear button when there's text
            suffixIcon: _bioController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: iconColor),
                    onPressed: () {
                      _bioController.clear();
                    },
                  )
                : null,
          ),
          maxLines: 3,
        ),
        SizedBox(height: 16),
        
        // Interests Field
        TextFormField(
          controller: _interestsController,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            labelText: 'الاهتمامات',
            labelStyle: TextStyle(color: primaryColor),
            hintText: 'أدخل اهتماماتك (مفصولة بفواصل)',
            hintStyle: TextStyle(color: hintColor),
            prefixIcon: Icon(Icons.favorite, color: iconColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor ?? Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            filled: true,
            fillColor: inputFillColor,
            // Show a clear button when there's text
            suffixIcon: _interestsController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: iconColor),
                    onPressed: () {
                      _interestsController.clear();
                    },
                  )
                : null,
          ),
        ),
        
        // Conditional fields for agricultural engineers
        if (_userType == 'agricultural_engineer') ...[
          SizedBox(height: 24),
          Text(
            'معلومات الخبير الزراعي',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          SizedBox(height: 16),
          
          // Here you can add fields for specialties, years of experience, etc.
          // These would follow the same pattern as the other fields
        ],
      ],
    );
  }

  Widget _buildActionButtons(Color primaryColor) {
    return Row(
      children: [
        if (_isFormDirty) 
          Expanded(
            flex: 1,
            child: OutlinedButton(
              onPressed: _resetForm,
              child: Text(
                'إلغاء التغييرات',
                style: TextStyle(
                  fontSize: 15,
                ),
              ),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                foregroundColor: primaryColor,
                side: BorderSide(color: primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        SizedBox(width: _isFormDirty ? 16 : 0),
        Expanded(
          flex: 2,
          child: ElevatedButton(
            onPressed: _isSaving || !_isFormDirty ? null : _saveProfile,
            child: _isSaving
                ? CircularProgressIndicator(color: Colors.white)
                : Text(
                    'حفظ التغييرات',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              disabledBackgroundColor: primaryColor.withOpacity(0.5),
              padding: EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 4,
            ),
          ),
        ),
      ],
    );
  }
}