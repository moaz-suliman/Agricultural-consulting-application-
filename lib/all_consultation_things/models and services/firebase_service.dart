import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/firestore_index_consultation_creator.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/message_model.dart';
// إضافة استيراد خدمة الإشعارات
import 'package:green_land_firebase/services/app_notification_service.dart';

class FirebaseService {
 // تغيير الوصول إلى عام
 final FirebaseFirestore firestore = FirebaseFirestore.instance;
 final FirebaseAuth _auth = FirebaseAuth.instance;
 final FirebaseMessaging _messaging = FirebaseMessaging.instance;
 // إنشاء كائن من خدمة الإشعارات
 final AppNotificationService _notificationService = AppNotificationService();

 // Authentication
 User? get currentUser => _auth.currentUser;
 
 // Check if user is currently viewing a specific chat
 Future<bool> isUserViewingChat(String userId, String consultationId) async {
   try {
     final docSnapshot = await firestore
         .collection('activeChats')
         .doc(userId)
         .get();
     
     if (!docSnapshot.exists) {
       return false;
     }
     
     final data = docSnapshot.data();
     return data != null && 
            data['consultationId'] == consultationId && 
            data['isActive'] == true;
   } catch (e) {
     print('Error checking if user is viewing chat: $e');
     return false;
   }
 }
 
 // Update user's active chat status
 Future<void> updateUserChatStatus(String consultationId, bool isActive) async {
   try {
     final userId = currentUser?.uid;
     if (userId == null) return;
     
     await firestore.collection('activeChats').doc(userId).set({
       'consultationId': consultationId,
       'isActive': isActive,
       'timestamp': FieldValue.serverTimestamp(),
     }, SetOptions(merge: true));
     
     print('Updated user chat status: isActive=$isActive for consultation=$consultationId');
   } catch (e) {
     print('Error updating user chat status: $e');
   }
 }
 
 // Mark messages as read
 Future<void> markMessagesAsRead(String consultationId, String currentUserId) async {
   try {
     // Get unread messages not sent by current user
     final messagesSnapshot = await firestore
         .collection('messages')
         .where('consultationId', isEqualTo: consultationId)
         .where('senderId', isNotEqualTo: currentUserId)
         .where('isRead', isEqualTo: false)
         .get();
     
     if (messagesSnapshot.docs.isEmpty) return;
     
     // Create batch update
     final batch = firestore.batch();
     for (final doc in messagesSnapshot.docs) {
       batch.update(doc.reference, {'isRead': true});
     }
     
     // Commit batch
     await batch.commit();
     print('Marked ${messagesSnapshot.docs.length} messages as read');
   } catch (e) {
     print('Error marking messages as read: $e');
   }
 }

 // Check and handle missing Firestore indexes
 Future<void> _handleQueryError(dynamic error, BuildContext context) async {
   final errorMessage = error.toString();
   if (errorMessage.contains('[cloud_firestore/failed-precondition]') && 
       errorMessage.contains('requires an index')) {
     // Show the index creation helper dialog
     FirestoreIndexCreator.showIndexCreationHelper(context, errorMessage);
   } else {
     // For other errors, just rethrow
     throw error;
   }
 }

 // Get user role from Firestore
 Future<String> getUserRole() async {
   try {
     final User? user = currentUser;
     if (user == null) throw 'المستخدم غير مسجل الدخول';

     final docSnapshot = await firestore.collection('users').doc(user.uid).get();
     
     if (!docSnapshot.exists) {
       throw 'لم يتم العثور على بيانات المستخدم';
     }
     
     final userType = docSnapshot.data()?['userType'] ?? '';
     
     // Convert Arabic role to English
     if (userType == 'مزارع') {
       return 'farmer';
     } else if (userType == 'مهندس زراعي') {
       return 'agricultural_engineer';
     } else if (userType == 'agricultural_engineer') {
       return 'agricultural_engineer'; // Already in English
     } else if (userType == 'farmer') {
       return 'farmer'; // Already in English
     } else {
       return userType; // Return as is if not matching known types
     }
   } catch (e) {
     throw 'خطأ في الحصول على نوع المستخدم: $e';
   }
 }

 // Get user type (original method for backward compatibility)
 Future<String> getUserType() async {
   try {
     final User? user = currentUser;
     if (user == null) throw 'المستخدم غير مسجل الدخول';

     final docSnapshot = await firestore.collection('users').doc(user.uid).get();
     
     if (!docSnapshot.exists) {
       throw 'لم يتم العثور على بيانات المستخدم';
     }
     
     return docSnapshot.data()?['userType'] ?? '';
   } catch (e) {
     throw 'خطأ في الحصول على نوع المستخدم: $e';
   }
 }

 // Get user data from Firestore
 Future<Map<String, dynamic>> getUserData() async {
   try {
     final User? user = currentUser;
     if (user == null) throw 'المستخدم غير مسجل الدخول';

     final docSnapshot = await firestore.collection('users').doc(user.uid).get();
     
     if (!docSnapshot.exists) {
       throw 'لم يتم العثور على بيانات المستخدم';
     }
     
     return docSnapshot.data() ?? {};
   } catch (e) {
     throw 'خطأ في الحصول على بيانات المستخدم: $e';
   }
 }

 // Get engineer data by ID
 Future<Map<String, dynamic>> getEngineerData(String engineerId) async {
   try {
     final docSnapshot = await firestore.collection('users').doc(engineerId).get();
     
     if (!docSnapshot.exists) {
       throw 'لم يتم العثور على بيانات المهندس';
     }
     
     return docSnapshot.data() ?? {};
   } catch (e) {
     throw 'خطأ في الحصول على بيانات المهندس: $e';
   }
 }

 // Get all agricultural engineers
 Future<List<Map<String, dynamic>>> getAllEngineers() async {
   try {
     // Query for both Arabic and English role/type names
     final querySnapshotArabic = await firestore
         .collection('users')
         .where('userType', isEqualTo: 'مهندس زراعي')
         .get();
     
     final querySnapshotEnglish = await firestore
         .collection('users')
         .where('userType', isEqualTo: 'agricultural_engineer')
         .get();
     
     // Combine results from both queries
     final arabicResults = querySnapshotArabic.docs.map((doc) => {
       'id': doc.id,
       ...doc.data(),
     }).toList();
     
     final englishResults = querySnapshotEnglish.docs.map((doc) => {
       'id': doc.id,
       ...doc.data(),
     }).toList();
     
     final combinedResults = [...arabicResults, ...englishResults];
     
     // Remove duplicates (in case a user has both types somehow)
     final Map<String, Map<String, dynamic>> uniqueEngineers = {};
     for (final engineer in combinedResults) {
       uniqueEngineers[engineer['id']] = engineer;
     }
     
     // Log the number of engineers found
     print('Found ${uniqueEngineers.length} engineers');
     
     // If no engineers found, throw a more specific error
     if (uniqueEngineers.isEmpty) {
       print('No engineers found in database');
       throw 'لم يتم العثور على مهندسين زراعيين في النظام';
     }
     
     return uniqueEngineers.values.toList();
   } catch (e) {
     print('Error in getAllEngineers: $e');
     throw 'خطأ في الحصول على المهندسين الزراعيين: $e';
   }
 }

 // Create a new consultation
 Future<String> createConsultation(ConsultationModel consultation) async {
   try {
     final docRef = firestore.collection('consultations').doc();
     consultation.id = docRef.id;
     
     await docRef.set(consultation.toJson());
     
     // إرسال إشعار للمهندس عن الاستشارة الجديدة
     try {
       // الحصول على اسم المزارع
       final userData = await getUserData();
       final farmerName = userData['username'] ?? 'مزارع';
       
       await _notificationService.sendConsultationNotification(
         title: 'استشارة جديدة',
         body: 'قام ${consultation.farmerName} بإرسال استشارة جديدة: ${consultation.title}',
         recipientId: consultation.engineerId,
         senderId: consultation.farmerId,
         senderName: farmerName,
         type: 'consultation',
         actionData: consultation.id,
         postTitle: consultation.title
       );
       
       print('تم إرسال إشعار الاستشارة الجديدة للمهندس');
     } catch (e) {
       print('خطأ في إرسال إشعار الاستشارة الجديدة: $e');
     }
     
     return docRef.id;
   } catch (e) {
     throw 'خطأ في إنشاء الاستشارة: $e';
   }
 }

 // Get consultations for farmer with context for error handling
 Future<List<ConsultationModel>> getFarmerConsultations({BuildContext? context}) async {
   try {
     final User? user = currentUser;
     if (user == null) throw 'المستخدم غير مسجل الدخول';

     final querySnapshot = await firestore
         .collection('consultations')
         .where('farmerId', isEqualTo: user.uid)
         .orderBy('createdAt', descending: true)
         .get();
     
     return querySnapshot.docs
         .map((doc) => ConsultationModel.fromJson(doc.data()))
         .toList();
   } catch (e) {
     // Handle index errors if context is provided
     if (context != null) {
       await _handleQueryError(e, context);
       // Return empty list if the error was handled
       return [];
     } else {
       // Re-throw the error if no context to handle it
       throw 'فشل في الحصول على الاستشارات: $e';
     }
   }
 }

 // Get consultations for engineer with context for error handling
 Future<List<ConsultationModel>> getEngineerConsultations({BuildContext? context}) async {
   try {
     final User? user = currentUser;
     if (user == null) throw 'المستخدم غير مسجل الدخول';

     final querySnapshot = await firestore
         .collection('consultations')
         .where('engineerId', isEqualTo: user.uid)
         .orderBy('createdAt', descending: true)
         .get();
     
     return querySnapshot.docs
         .map((doc) => ConsultationModel.fromJson(doc.data()))
         .toList();
   } catch (e) {
     // Handle index errors if context is provided
     if (context != null) {
       await _handleQueryError(e, context);
       // Return empty list if the error was handled
       return [];
     } else {
       // Re-throw the error if no context to handle it
       throw 'فشل في الحصول على الاستشارات: $e';
     }
   }
 }

 // Get consultation by ID
 Future<ConsultationModel> getConsultation(String consultationId) async {
   try {
     final docSnapshot = await firestore
         .collection('consultations')
         .doc(consultationId)
         .get();
     
     if (!docSnapshot.exists) {
       throw 'لم يتم العثور على الاستشارة';
     }
     
     return ConsultationModel.fromJson(docSnapshot.data()!);
   } catch (e) {
     throw 'خطأ في الحصول على الاستشارة: $e';
   }
 }

 // Update consultation
 Future<void> updateConsultation(ConsultationModel consultation) async {
   try {
     await firestore
         .collection('consultations')
         .doc(consultation.id)
         .update(consultation.toJson());
   } catch (e) {
     throw 'خطأ في تحديث الاستشارة: $e';
   }
 }

 // Update consultation status
 Future<void> updateConsultationStatus(String consultationId, String status) async {
   try {
     final consultation = await getConsultation(consultationId);
     final oldStatus = consultation.status;
     consultation.status = status;
     consultation.updatedAt = DateTime.now();
     
     await updateConsultation(consultation);
     
     // إرسال إشعار للمزارع بتغيير حالة الاستشارة
     try {
       // الحصول على اسم المهندس
       final engineerData = await getEngineerData(consultation.engineerId);
       final engineerName = engineerData['username'] ?? 'مهندس زراعي';
       
       String title = '';
       String body = '';
       
       switch (status) {
         case ConsultationModel.STATUS_IN_PROGRESS:
           title = 'تم قبول الاستشارة';
           body = 'قام المهندس $engineerName بقبول استشارتك: ${consultation.title}';
           break;
         case ConsultationModel.STATUS_REJECTED:
           title = 'تم رفض الاستشارة';
           body = 'قام المهندس $engineerName برفض استشارتك: ${consultation.title}';
           break;
         case ConsultationModel.STATUS_COMPLETED:
           title = 'تم إنهاء الاستشارة';
           body = 'قام المهندس $engineerName بإنهاء استشارتك: ${consultation.title}';

           // إذا تم إنهاء الاستشارة، أرسل إشعار أيضًا للمهندس للتأكيد
           await _notificationService.sendConsultationNotification(
             title: 'اكتملت الاستشارة',
             body: 'تم إنهاء الاستشارة مع ${consultation.farmerName} بنجاح: ${consultation.title}',
             recipientId: consultation.engineerId,
             senderId: consultation.farmerId,
             senderName: consultation.farmerName,
             type: 'consultation_completed',
             actionData: consultation.id,
             postTitle: consultation.title
           );
           break;
       }
       
       // إرسال الإشعار للمزارع
       if (title.isNotEmpty) {
         await _notificationService.sendConsultationNotification(
           title: title,
           body: body,
           recipientId: consultation.farmerId,
           senderId: consultation.engineerId,
           senderName: engineerName,
           type: 'consultation_status',
           actionData: consultation.id,
           postTitle: consultation.title
         );
         
         print('تم إرسال إشعار تغيير حالة الاستشارة للمزارع');
       }
     } catch (e) {
       print('خطأ في إرسال إشعار تغيير حالة الاستشارة: $e');
     }
   } catch (e) {
     throw 'خطأ في تحديث حالة الاستشارة: $e';
   }
 }

 // Update consultation datetime
 Future<void> updateConsultationDateTime(String consultationId, DateTime dateTime) async {
   try {
     final consultation = await getConsultation(consultationId);
     
     if (consultation.isDateTimeEdited) {
       throw 'لا يمكن تعديل الموعد أكثر من مرة';
     }
     
     consultation.dateTime = dateTime;
     consultation.isDateTimeEdited = true;
     consultation.updatedAt = DateTime.now();
     
     await updateConsultation(consultation);
     
     // إرسال إشعار للمهندس بتغيير موعد الاستشارة
     try {
       await _notificationService.sendConsultationNotification(
         title: 'تم تغيير موعد الاستشارة',
         body: 'قام ${consultation.farmerName} بتغيير موعد الاستشارة: ${consultation.title}',
         recipientId: consultation.engineerId,
         senderId: consultation.farmerId,
         senderName: consultation.farmerName,
         type: 'consultation_datetime',
         actionData: consultation.id,
         postTitle: consultation.title
       );
       
       print('تم إرسال إشعار تغيير موعد الاستشارة للمهندس');
     } catch (e) {
       print('خطأ في إرسال إشعار تغيير موعد الاستشارة: $e');
     }
   } catch (e) {
     throw 'خطأ في تحديث موعد الاستشارة: $e';
   }
 }

 // Delete consultation
 Future<void> deleteConsultation(String consultationId) async {
   try {
     final consultation = await getConsultation(consultationId);
     
     // Delete all messages related to this consultation
     final messagesSnapshot = await firestore
         .collection('messages')
         .where('consultationId', isEqualTo: consultationId)
         .get();
     
     final batch = firestore.batch();
     
     for (var doc in messagesSnapshot.docs) {
       batch.delete(doc.reference);
     }
     
     // Delete the consultation
     batch.delete(firestore.collection('consultations').doc(consultationId));
     
     await batch.commit();
     
     // إرسال إشعار للمهندس بحذف الاستشارة
     try {
       await _notificationService.sendConsultationNotification(
         title: 'تم حذف الاستشارة',
         body: 'قام ${consultation.farmerName} بحذف استشارة: ${consultation.title}',
         recipientId: consultation.engineerId,
         senderId: consultation.farmerId,
         senderName: consultation.farmerName,
         type: 'consultation_deleted',
         actionData: '',
         postTitle: consultation.title
       );
       
       print('تم إرسال إشعار حذف الاستشارة للمهندس');
     } catch (e) {
       print('خطأ في إرسال إشعار حذف الاستشارة: $e');
     }
   } catch (e) {
     throw 'خطأ في حذف الاستشارة: $e';
   }
 }

 // Add a new message
 Future<String> addMessage(MessageModel message) async {
   try {
     // Make sure the message has isRead field set
     if (!message.toJson().containsKey('isRead')) {
       message = MessageModel(
         id: message.id,
         consultationId: message.consultationId,
         senderId: message.senderId,
         senderName: message.senderName,
         content: message.content,
         contentType: message.contentType,
         createdAt: message.createdAt,
         isRead: false // Set default unread status
       );
     }
     
     final docRef = firestore.collection('messages').doc();
     message.id = docRef.id;
     
     await docRef.set(message.toJson());
     
     // Get the consultation to determine the recipient
     final consultation = await getConsultation(message.consultationId);
     
     // Determine the recipient based on sender
     String recipientId = '';
     if (message.senderId == consultation.farmerId) {
       recipientId = consultation.engineerId;
     } else {
       recipientId = consultation.farmerId;
     }
     
     // Check if the recipient is currently viewing this chat
     final isRecipientActive = await isUserViewingChat(recipientId, message.consultationId);
     
     // Only send notification if recipient is not in the chat
     if (!isRecipientActive) {
       try {
         // Handle different message types for display
         String contentPreview = '';
         if (message.contentType == MessageModel.TYPE_IMAGE) {
           contentPreview = 'صورة';
         } else {
           // Truncate text message if needed
           contentPreview = message.content.length > 50 
               ? '${message.content.substring(0, 47)}...'
               : message.content;
         }
         
         await _notificationService.sendConsultationNotification(
           title: 'رسالة جديدة من ${message.senderName}',
           body: '$contentPreview - ${consultation.title}',
           recipientId: recipientId,
           senderId: message.senderId,
           senderName: message.senderName,
           type: 'consultation_message',
           actionData: message.consultationId,
           postTitle: consultation.title
         );
         
         print('تم إرسال إشعار رسالة جديدة للمستلم: $recipientId');
       } catch (e) {
         print('خطأ في إرسال إشعار رسالة جديدة: $e');
       }
     } else {
       print('المستلم نشط حاليًا في المحادثة، لم يتم إرسال إشعار');
     }
     
     return docRef.id;
   } catch (e) {
     throw 'خطأ في إرسال الرسالة: $e';
   }
 }

 // Get messages for consultation with ordering control
 Stream<List<MessageModel>> getMessagesStream(String consultationId, {bool orderDescending = false}) {
   return firestore
       .collection('messages')
       .where('consultationId', isEqualTo: consultationId)
       .orderBy('createdAt', descending: orderDescending) // Control sort order
       .snapshots()
       .map((snapshot) {
         return snapshot.docs
             .map((doc) {
               final data = doc.data();
               final MessageModel message = MessageModel.fromJson(data);
               // Ensure the ID is set
               message.id = doc.id;
               return message;
             })
             .toList();
       });
 }

 // Rate engineer and update total consultations count
 // تعديل طريقة rateEngineer في FirebaseService
 Future<void> rateEngineer(String engineerId, double rating, String feedback) async {
   try {
     final docRef = firestore.collection('users').doc(engineerId);
     
     await firestore.runTransaction((transaction) async {
       final docSnapshot = await transaction.get(docRef);
       
       if (!docSnapshot.exists) {
         throw 'لم يتم العثور على بيانات المهندس';
       }
       
       final userData = docSnapshot.data()!;
       
       // تحديث إجمالي التقييمات والعدد
       double totalRating = userData['totalRating'] ?? 0.0;
       int ratingCount = userData['ratingCount'] ?? 0;
       int consultationsCount = userData['consultationsCount'] ?? 0;
       
       totalRating += rating;
       ratingCount++;
       consultationsCount++;
       
       transaction.update(docRef, {
         'totalRating': totalRating,
         'ratingCount': ratingCount,
         'consultationsCount': consultationsCount,
         'averageRating': totalRating / ratingCount,
       });
     });

     // إرسال إشعار للمهندس بالتقييم الجديد
     try {
       final userData = await getUserData();
       final farmerName = userData['username'] ?? 'مزارع';
       
       await _notificationService.sendConsultationNotification(
         title: 'تقييم جديد',
         body: 'قام $farmerName بتقييم خدمتك بـ $rating نجوم',
         recipientId: engineerId,
         senderId: currentUser!.uid,
         senderName: farmerName,
         type: 'engineer_rating',
         actionData: '',
         postTitle: feedback.isNotEmpty ? 'ملاحظات: $feedback' : ''
       );
       
       print('تم إرسال إشعار التقييم للمهندس');
     } catch (e) {
       print('خطأ في إرسال إشعار التقييم: $e');
     }
   } catch (e) {
     throw 'خطأ في تقييم المهندس: $e';
   }
 }

 // Create a test engineer for debugging
 Future<String> createTestEngineer(String username) async {
   try {
     final docRef = await firestore.collection('users').add({
       'username': username,
       'userType': 'مهندس زراعي',
       'email': 'test_engineer_${DateTime.now().millisecondsSinceEpoch}@example.com',
       'createdAt': FieldValue.serverTimestamp(),
       'totalRating': 0.0,
       'ratingCount': 0,
       'consultationsCount': 0,
     });
     
     return docRef.id;
   } catch (e) {
     throw 'خطأ في إنشاء مهندس اختبار: $e';
   }
 }

 // FCM Token Management
 Future<void> saveUserFCMToken() async {
   try {
     final User? user = currentUser;
     if (user == null) return;

     final token = await _messaging.getToken();
     if (token == null) return;

     await firestore.collection('users').doc(user.uid).update({
       'fcmToken': token,
     });
   } catch (e) {
     print('Error saving FCM token: $e');
   }
 }

 // Update consultation status with a rejection reason
 Future<void> updateConsultationStatusWithReason(String consultationId, String status, String reason) async {
   try {
     final consultation = await getConsultation(consultationId);
     consultation.status = status;
     consultation.updatedAt = DateTime.now();
     
     // Add rejection reason to the consultation if it's being rejected
     if (status == ConsultationModel.STATUS_REJECTED) {
       // Update consultation with rejection reason
       await firestore
           .collection('consultations')
           .doc(consultationId)
           .update({
             'status': status,
             'updatedAt': FieldValue.serverTimestamp(),
             'rejectionReason': reason,
           });
     } else {
       // Otherwise, just update status
       await updateConsultation(consultation);
     }
     
     // Send notification to farmer about rejection with reason
     try {
       // Get engineer data for notification
       final engineerData = await getEngineerData(consultation.engineerId);
       final engineerName = engineerData['username'] ?? 'مهندس زراعي';
       
       // Create notification message
       final title = 'تم رفض الاستشارة';
       final body = 'قام المهندس $engineerName برفض استشارتك: ${consultation.title}';
       
       // Send notification to farmer
       await _notificationService.sendConsultationNotification(
         title: title,
         body: body,
         recipientId: consultation.farmerId,
         senderId: consultation.engineerId,
         senderName: engineerName,
         type: 'consultation_rejected',
         actionData: consultation.id,
         postTitle: consultation.title
       );
       
       print('تم إرسال إشعار رفض الاستشارة للمزارع');
     } catch (e) {
       print('خطأ في إرسال إشعار رفض الاستشارة: $e');
     }
   } catch (e) {
     throw 'خطأ في تحديث حالة الاستشارة: $e';
   }
 }
}