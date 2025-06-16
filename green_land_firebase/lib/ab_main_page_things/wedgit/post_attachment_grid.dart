import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:green_land_firebase/wedgites/leaf_loading.dart';
import '../models/post.dart';
import '../services/file_service.dart';

class PostAttachmentGrid extends StatelessWidget {
  final List<PostAttachment> attachments;
  final Function(PostAttachment)? onAttachmentTap;
  final bool compact;
  
  const PostAttachmentGrid({
    Key? key,
    required this.attachments,
    this.onAttachmentTap,
    this.compact = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    
    // Filter attachments by type
    final imageAttachments = attachments.where((a) => a.type == 'image').toList();
    final otherAttachments = attachments.where((a) => a.type != 'image').toList();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Show image attachments in a grid
        if (imageAttachments.isNotEmpty)
          _buildImageAttachments(context, imageAttachments),
          
        // Show documents and other files as a list
        if (otherAttachments.isNotEmpty)
          _buildOtherAttachments(context, otherAttachments),
      ],
    );
  }
  
  Widget _buildImageAttachments(BuildContext context, List<PostAttachment> images) {
    final int itemCount = images.length;
    
    // If there's just one image, show it in full width
    if (itemCount == 1) {
      return _buildSingleImage(context, images[0]);
    }
    
    // For multiple images, use a grid
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: itemCount == 2 ? 2 : 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1.0,
      ),
      itemCount: compact && itemCount > 6 ? 6 : itemCount,
      itemBuilder: (context, index) {
        // If there are more than 6 images and we're in compact mode, show a +X indicator on the last item
        if (compact && itemCount > 6 && index == 5) {
          return _buildMoreImagesIndicator(context, itemCount - 5);
        }
        
        final attachment = images[index];
        
        // Wrap in RepaintBoundary for better rendering performance
        return RepaintBoundary(
          child: _buildImageThumbnail(context, attachment),
        );
      },
    );
  }
  
  Widget _buildSingleImage(BuildContext context, PostAttachment image) {
    return GestureDetector(
      onTap: () => onAttachmentTap?.call(image),
      child: Container(
        width: double.infinity,
        height: compact ? 150 : 200,
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: image.url,
            fit: BoxFit.cover,
            // Add memory optimizations for image caching
            memCacheWidth: compact ? 600 : 1200,
            fadeInDuration: const Duration(milliseconds: 200),
            placeholder: (context, url) => const Center(
              child: PlantLoadingIndicator(),
            ),
            errorWidget: (context, url, error) => const Center(
              child: Icon(Icons.error),
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildImageThumbnail(BuildContext context, PostAttachment image) {
    return GestureDetector(
      onTap: () => onAttachmentTap?.call(image),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: CachedNetworkImage(
          imageUrl: image.url,
          fit: BoxFit.cover,
          // Add memory optimizations for image caching - smaller thumbnails
          memCacheWidth: 300,
          memCacheHeight: 300,
          fadeInDuration: const Duration(milliseconds: 200),
          placeholder: (context, url) => Container(
            color: Colors.grey[300],
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: PlantLoadingIndicator(),
              ),
            ),
          ),
          errorWidget: (context, url, error) => Container(
            color: Colors.grey[300],
            child: const Center(
              child: Icon(Icons.error, size: 24),
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildMoreImagesIndicator(BuildContext context, int remainingCount) {
    return GestureDetector(
      onTap: () => onAttachmentTap?.call(attachments[5]),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.4),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Center(
          child: Text(
            '+$remainingCount',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 24,
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildOtherAttachments(BuildContext context, List<PostAttachment> files) {
    // If in compact mode, limit to 3 files
    final displayFiles = compact && files.length > 3 
        ? files.sublist(0, 3) 
        : files;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: displayFiles.length,
          itemBuilder: (context, index) {
            final file = displayFiles[index];
            
            // Wrap in RepaintBoundary for better rendering performance
            return RepaintBoundary(
              child: _buildFileItem(context, file),
            );
          },
        ),
        
        // If there are more files and we're in compact mode, show a "Show more" button
        if (compact && files.length > 3)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton(
              onPressed: () {
                // Show all files in a dialog or navigate to a detail view
                _showAllFilesDialog(context, files);
              },
              child: Text(
                'عرض ${files.length - 3} ملفات إضافية',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
  
  Widget _buildFileItem(BuildContext context, PostAttachment file) {
    final IconData icon = FileService.getFileIcon(file.type);
    final Color iconColor = FileService.getFileColor(file.type);
    
    return Card(
      elevation: 0,
      color: Colors.grey.withOpacity(0.1),
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: () => onAttachmentTap?.call(file),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name ?? 'File',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (file.size != null)
                      Text(
                        _formatFileSize(file.size!),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.download, size: 20, color: Colors.grey[600]),
            ],
          ),
        ),
      ),
    );
  }
  
  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }
  
  void _showAllFilesDialog(BuildContext context, List<PostAttachment> files) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'جميع الملفات المرفقة',
          textAlign: TextAlign.center,
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 300, // Set a fixed height instead of using constraints
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: files.length,
            itemBuilder: (context, index) {
              return _buildFileItem(context, files[index]);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}