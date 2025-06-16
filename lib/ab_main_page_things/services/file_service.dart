import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'dart:convert';
import '../models/post.dart';

class FileService {
  static const String imgbbApiKey = 'b2bd3e6640345175405d92f6162ef07c';
  static const int maxFileSizeMB = 10; // Maximum file size in MB
  static const int maxAttachments = 10; // Maximum number of attachments per post
  
  // File picker for multiple images
  static Future<List<File>> pickMultipleImages({bool allowMultiple = true}) async {
    try {
      final ImagePicker picker = ImagePicker();
      
      if (allowMultiple) {
        final List<XFile> pickedFiles = await picker.pickMultiImage(
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 80,
        );
        
        if (pickedFiles.isEmpty) return [];
        
        return pickedFiles.map((xFile) => File(xFile.path)).toList();
      } else {
        final XFile? pickedFile = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 80,
        );
        
        if (pickedFile == null) return [];
        
        return [File(pickedFile.path)];
      }
    } catch (e) {
      debugPrint('Error picking images: $e');
      return [];
    }
  }
  
  // File picker for documents
  static Future<List<File>> pickDocuments() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'rtf'],
        allowMultiple: true,
      );
      
      if (result == null || result.files.isEmpty) return [];
      
      List<File> files = [];
      for (var file in result.files) {
        if (file.path != null) {
          // Check file size
          File pickedFile = File(file.path!);
          int fileSizeInBytes = await pickedFile.length();
          double fileSizeInMB = fileSizeInBytes / (1024 * 1024);
          
          if (fileSizeInMB <= maxFileSizeMB) {
            files.add(pickedFile);
          } else {
            debugPrint('File ${file.name} exceeds maximum size of $maxFileSizeMB MB');
          }
          
          // Limit the number of files
          if (files.length >= maxAttachments) break;
        }
      }
      
      return files;
    } catch (e) {
      debugPrint('Error picking documents: $e');
      return [];
    }
  }
  
  // Upload a single file to ImgBB
  static Future<PostAttachment?> uploadFileToImgBB(File file) async {
    try {
      // Get file name and extension
      final String fileName = path.basename(file.path);
      final String? mimeType = lookupMimeType(file.path);
      final String fileType = _getFileTypeFromMime(mimeType);
      
      // Create multipart request
      var request = http.MultipartRequest(
        'POST', 
        Uri.parse('https://api.imgbb.com/1/upload?key=$imgbbApiKey')
      );
      
      // Add file to request
      request.files.add(
        await http.MultipartFile.fromPath(
          'image', 
          file.path,
          filename: fileName,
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
        // Create attachment object
        return PostAttachment(
          url: jsonData['data']['url'],
          type: fileType,
          name: fileName,
          size: await file.length(),
          thumbnailUrl: fileType != 'image' ? jsonData['data']['thumb']['url'] : null,
        );
      } else {
        throw Exception('Failed to upload file: ${jsonData['error']['message']}');
      }
    } catch (e) {
      debugPrint('Error uploading file: $e');
      return null;
    }
  }
  
  // Upload multiple files
  static Future<List<PostAttachment>> uploadMultipleFiles(List<File> files) async {
    List<PostAttachment> attachments = [];
    
    for (var file in files) {
      // Limit the number of attachments
      if (attachments.length >= maxAttachments) break;
      
      final attachment = await uploadFileToImgBB(file);
      if (attachment != null) {
        attachments.add(attachment);
      }
    }
    
    return attachments;
  }
  
  // Get file type from MIME type
  static String _getFileTypeFromMime(String? mimeType) {
    if (mimeType == null) return 'unknown';
    
    if (mimeType.startsWith('image/')) {
      return 'image';
    } else if (mimeType.startsWith('video/')) {
      return 'video';
    } else if (mimeType.startsWith('audio/')) {
      return 'audio';
    } else if (mimeType == 'application/pdf') {
      return 'pdf';
    } else if (mimeType.contains('wordprocessingml') || 
              mimeType.contains('msword') ||
              mimeType.contains('opendocument.text')) {
      return 'doc';
    } else if (mimeType.contains('spreadsheetml') || 
              mimeType.contains('excel') ||
              mimeType.contains('opendocument.spreadsheet')) {
      return 'spreadsheet';
    } else if (mimeType.contains('presentationml') || 
              mimeType.contains('powerpoint') ||
              mimeType.contains('opendocument.presentation')) {
      return 'presentation';
    } else {
      return 'file';
    }
  }
  
  // Generate a thumbnail for file types that need it
  static Future<String?> generateThumbnail(File file) async {
    // This would need a proper implementation based on the file type
    // For now, we'll just return null and let the server handle thumbnails
    return null;
  }
  
  // Get file icon based on file type
  static IconData getFileIcon(String fileType) {
    switch (fileType) {
      case 'image':
        return Icons.image;
      case 'video':
        return Icons.videocam;
      case 'audio':
        return Icons.audiotrack;
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
        return Icons.description;
      case 'spreadsheet':
        return Icons.table_chart;
      case 'presentation':
        return Icons.slideshow;
      default:
        return Icons.insert_drive_file;
    }
  }
  
  // Get color based on file type
  static Color getFileColor(String fileType) {
    switch (fileType) {
      case 'image':
        return Colors.blue;
      case 'video':
        return Colors.red;
      case 'audio':
        return Colors.purple;
      case 'pdf':
        return Colors.red;
      case 'doc':
        return Colors.blue.shade800;
      case 'spreadsheet':
        return Colors.green;
      case 'presentation':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }
}