import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';

class ImageHelper {
  static final ImagePicker _picker = ImagePicker();
  
  // ImgBB API key - consider storing this in a more secure way
  static const String imgbbApiKey = 'b2bd3e6640345175405d92f6162ef07c';
  
  /// Pick an image from gallery with compression options
  static Future<File?> pickImageFromGallery({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxWidth ?? 1000,
        maxHeight: maxHeight ?? 1000,
        imageQuality: imageQuality ?? 85,
      );
      
      if (pickedFile != null) {
        return File(pickedFile.path);
      }
      return null;
    } catch (e) {
      debugPrint('Error picking image: $e');
      return null;
    }
  }

  /// Upload image to ImgBB service
  static Future<String?> uploadImageToImgBB(File imageFile) async {
    try {
      // Create multipart request
      var request = http.MultipartRequest(
        'POST', 
        Uri.parse('https://api.imgbb.com/1/upload?key=$imgbbApiKey')
      );
      
      // Add file to request
      request.files.add(
        await http.MultipartFile.fromPath(
          'image', 
          imageFile.path
        )
      );
      
      // Send request
      var response = await request.send();
      
      // Get response
      var responseData = await response.stream.toBytes();
      var responseString = String.fromCharCodes(responseData);
      var jsonData = json.decode(responseString);
      
      // Check if upload was successful
      if (response.statusCode == 200 && jsonData['success'] == true) {
        return jsonData['data']['url'];
      } else {
        throw Exception('Failed to upload image: ${jsonData['error']['message']}');
      }
    } catch (e) {
      debugPrint("Error uploading image: $e");
      return null;
    }
  }
}