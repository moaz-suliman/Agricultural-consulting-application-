import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FirestoreIndexCreator {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // This method creates the necessary indexes for the consultations collection
  static Future<void> createConsultationIndexes() async {
    try {
      // Create a test document to trigger the index creation
      final testDocRef = _firestore.collection('_test_indexes').doc();
      
      // Create a batch to perform multiple operations
      final batch = _firestore.batch();
      
      // Create a temporary document
      batch.set(testDocRef, {
        'timestamp': FieldValue.serverTimestamp(),
        'testField': 'This is a test document to create indexes',
      });
      
      // Commit the batch
      await batch.commit();
      
      // Now try to perform the queries that need indexes
      try {
        // 1. Query for farmer consultations with ordering
        await _firestore
            .collection('consultations')
            .where('farmerId', isEqualTo: 'test_farmer_id')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();
        
        // 2. Query for engineer consultations with ordering
        await _firestore
            .collection('consultations')
            .where('engineerId', isEqualTo: 'test_engineer_id')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();
        
        // 3. Query for consultations by status with ordering
        await _firestore
            .collection('consultations')
            .where('status', isEqualTo: 'pending')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();
        
      } catch (e) {
        // The index error will be caught here
        // We'll extract the URL to create the index
        final errorMessage = e.toString();
        
        if (errorMessage.contains('https://console.firebase.google.com')) {
          // Extract the URL
          final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s]+').firstMatch(errorMessage);
          
          if (urlMatch != null) {
            final indexUrl = urlMatch.group(0)!;
            // Try to programmatically request the index creation
            await _requestIndexCreation(indexUrl);
          }
        }
      }
      
      // Clean up the test document
      await testDocRef.delete();
      
    } catch (e) {
      print('Error creating indexes: $e');
    }
  }
  
  // This method attempts to automate the index creation by parsing the URL
  // Note: This is a simplified approach and may not work in all environments
  static Future<void> _requestIndexCreation(String indexUrl) async {
    try {
      // Parse the necessary components from the URL
      // This is a placeholder as direct API access to create indexes requires Firebase Admin SDK
      // which is not available in Flutter
      print('Index URL extracted: $indexUrl');
      
      // For now, we'll just provide detailed instructions on how to create the index
      print('To create the index, please visit the URL above in your browser.');
    } catch (e) {
      print('Error requesting index creation: $e');
    }
  }
  
  // This method shows a dialog to help the user create the index
  static void showIndexCreationHelper(BuildContext context, String errorMessage) {
    // Extract the URL from the error message
    final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s]+').firstMatch(errorMessage);
    final indexUrl = urlMatch?.group(0) ?? '';
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('إنشاء فهرس Firestore'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'يلزم إنشاء فهرس Firestore لعرض الاستشارات. يرجى اتباع الخطوات التالية:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text('1. انقر على زر "فتح صفحة إنشاء الفهرس" أدناه'),
            const Text('2. سجل دخول إلى حساب Firebase إذا طُلب منك ذلك'),
            const Text('3. انقر على زر "إنشاء الفهرس" في الصفحة التي ستفتح'),
            const Text('4. انتظر بضع دقائق حتى يتم إنشاء الفهرس'),
            const Text('5. عد إلى التطبيق وأعد المحاولة'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.amber),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ملاحظة: يجب عليك القيام بهذه الخطوة مرة واحدة فقط لكل نوع من الاستعلامات.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('إلغاء'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.open_in_new),
            label: const Text('فتح صفحة إنشاء الفهرس'),
            onPressed: () async {
              // Here we would ideally open the URL directly
              // Since we can't do that in this example, we'll copy it to clipboard
              await _launchIndexCreationUrl(context, indexUrl);
            },
          ),
        ],
      ),
    );
  }
  
  // Method to copy URL to clipboard or launch it if possible
  static Future<void> _launchIndexCreationUrl(BuildContext context, String url) async {
    try {
      // In a real implementation, you would use url_launcher package
      // For now, we'll just show a message with the URL
      
      // Copy to clipboard
      await Clipboard.setData(ClipboardData(text: url));
      
      // Show a message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم نسخ الرابط إلى الحافظة. يرجى فتحه في المتصفح.'),
          duration: Duration(seconds: 5),
        ),
      );
      
      // Close the dialog
      Navigator.of(context).pop();
      
    } catch (e) {
      print('Error launching URL: $e');
    }
  }
}