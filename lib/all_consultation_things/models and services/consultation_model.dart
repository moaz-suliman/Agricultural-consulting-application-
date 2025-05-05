import 'package:cloud_firestore/cloud_firestore.dart';

class ConsultationModel {
  String id;
  String title;
  String description;
  String imageUrl;
  DateTime dateTime;
  String farmerId;
  String farmerName;
  String engineerId;
  String engineerName;
  String status;
  bool isDateTimeEdited;
  DateTime createdAt;
  DateTime updatedAt;
  
  // Added fields for rejection reason and rating
  String? rejectionReason;
  double? rating;
  String? ratingFeedback;
  
  // Status constants
  static const String STATUS_PENDING = 'معلق';
  static const String STATUS_IN_PROGRESS = 'قيد التنفيذ';
  static const String STATUS_COMPLETED = 'مكتملة';
  static const String STATUS_REJECTED = 'مرفوضة';
  
  ConsultationModel({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.dateTime,
    required this.farmerId,
    required this.farmerName,
    required this.engineerId,
    required this.engineerName,
    required this.status,
    required this.isDateTimeEdited,
    required this.createdAt,
    required this.updatedAt,
    this.rejectionReason,
    this.rating,
    this.ratingFeedback,
  });
  
  // Create a new instance with the same properties
  ConsultationModel copyWith({
    String? id,
    String? title,
    String? description,
    String? imageUrl,
    DateTime? dateTime,
    String? farmerId,
    String? farmerName,
    String? engineerId,
    String? engineerName,
    String? status,
    bool? isDateTimeEdited,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? rejectionReason,
    double? rating,
    String? ratingFeedback,
  }) {
    return ConsultationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      dateTime: dateTime ?? this.dateTime,
      farmerId: farmerId ?? this.farmerId,
      farmerName: farmerName ?? this.farmerName,
      engineerId: engineerId ?? this.engineerId,
      engineerName: engineerName ?? this.engineerName,
      status: status ?? this.status,
      isDateTimeEdited: isDateTimeEdited ?? this.isDateTimeEdited,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rating: rating ?? this.rating,
      ratingFeedback: ratingFeedback ?? this.ratingFeedback,
    );
  }
  
  factory ConsultationModel.fromJson(Map<String, dynamic> json) {
    return ConsultationModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      dateTime: (json['dateTime'] as Timestamp).toDate(),
      farmerId: json['farmerId'] ?? '',
      farmerName: json['farmerName'] ?? '',
      engineerId: json['engineerId'] ?? '',
      engineerName: json['engineerName'] ?? '',
      status: json['status'] ?? STATUS_PENDING,
      isDateTimeEdited: json['isDateTimeEdited'] ?? false,
      createdAt: (json['createdAt'] as Timestamp).toDate(),
      updatedAt: (json['updatedAt'] as Timestamp).toDate(),
      rejectionReason: json['rejectionReason'],
      rating: json['rating'] != null ? (json['rating'] as num).toDouble() : null,
      ratingFeedback: json['ratingFeedback'],
    );
  }
  
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
      'dateTime': Timestamp.fromDate(dateTime),
      'farmerId': farmerId,
      'farmerName': farmerName,
      'engineerId': engineerId,
      'engineerName': engineerName,
      'status': status,
      'isDateTimeEdited': isDateTimeEdited,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (rating != null) 'rating': rating,
      if (ratingFeedback != null) 'ratingFeedback': ratingFeedback,
    };
  }
}