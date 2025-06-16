import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class ImageService {
  // ImgBB API key - you should store this more securely in production
  static const String apiKey = 'b2bd3e6640345175405d92f6162ef07c';
  
  // Pick image from gallery
  static Future<File?> pickImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
      );
      
      if (pickedFile == null) return null;
      
      return File(pickedFile.path);
    } catch (e) {
      debugPrint('Error picking image: $e');
      return null;
    }
  }
  
  // Capture image from camera
  static Future<File?> captureImage() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 70,
      );
      
      if (pickedFile == null) return null;
      
      return File(pickedFile.path);
    } catch (e) {
      debugPrint('Error capturing image: $e');
      return null;
    }
  }
  
  // Upload image to ImgBB
  static Future<String?> uploadImageToImgBB(File imageFile) async {
    try {
      // Create multipart request
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.imgbb.com/1/upload?key=$apiKey'),
      );
      
      // Read file as bytes
      final bytes = await imageFile.readAsBytes();
      
      // Add file to request
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          bytes,
          filename: 'image.jpg',
        ),
      );
      
      // Send request
      final response = await request.send();
      
      // Check response
      if (response.statusCode == 200) {
        final responseString = await response.stream.bytesToString();
        final jsonData = json.decode(responseString);
        
        // Return direct URL of uploaded image
        if (jsonData['success'] == true) {
          return jsonData['data']['url'];
        } else {
          throw 'API response indicates failure';
        }
      } else {
        throw 'Server returned status code ${response.statusCode}';
      }
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return null;
    }
  }
}