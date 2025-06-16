import 'dart:io';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/image_service.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_theme.dart';

class ChatInput extends StatefulWidget {
  final Function(String) onSendText;
  final Function(File) onSendImage;
  
  const ChatInput({
    Key? key,
    required this.onSendText,
    required this.onSendImage,
  }) : super(key: key);

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final TextEditingController _textController = TextEditingController();
  bool _isComposing = false;
  
  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }
  
  void _handleSubmitted(String text) {
    _textController.clear();
    setState(() {
      _isComposing = false;
    });
    widget.onSendText(text);
  }
  
  Future<void> _handleImageSelection() async {
    final imageFile = await ImageService.pickImage();
    if (imageFile != null) {
      widget.onSendImage(imageFile);
    }
  }
  
  Future<void> _handleCameraCapture() async {
    final imageFile = await ImageService.captureImage();
    if (imageFile != null) {
      widget.onSendImage(imageFile);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            spreadRadius: 1,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          // Camera Button
          IconButton(
            icon: const Icon(Icons.camera_alt),
            color: AppTheme.primaryColor,
            onPressed: _handleCameraCapture,
            tooltip: 'التقاط صورة',
          ),
          
          // Gallery Button
          IconButton(
            icon: const Icon(Icons.photo_library),
            color: AppTheme.primaryColor,
            onPressed: _handleImageSelection,
            tooltip: 'اختيار صورة',
          ),
          
          // Text Input
          Expanded(
            child: TextField(
              controller: _textController,
              onChanged: (text) {
                setState(() {
                  _isComposing = text.trim().isNotEmpty;
                });
              },
              onSubmitted: _isComposing ? _handleSubmitted : null,
              decoration: InputDecoration(
                hintText: 'اكتب رسالة...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              textInputAction: TextInputAction.send,
              maxLines: null,
            ),
          ),
          
          // Send Button
          IconButton(
            icon: const Icon(Icons.send),
            color: _isComposing ? AppTheme.primaryColor : Colors.grey,
            onPressed: _isComposing
                ? () => _handleSubmitted(_textController.text)
                : null,
            tooltip: 'إرسال',
          ),
        ],
      ),
    );
  }
}