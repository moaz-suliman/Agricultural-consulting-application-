import 'dart:async';
import 'package:flutter/material.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/consultation_model.dart';
import 'package:green_land_firebase/all_consultation_things/models%20and%20services/firebase_service.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/app_loader.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/consultation_card.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/empty_state.dart';
import 'package:green_land_firebase/all_consultation_things/theme%20and%20ui%20component/error_view.dart';
import 'package:green_land_firebase/all_consultation_things/create_consultation_screen.dart';
import 'package:green_land_firebase/all_consultation_things/consultation_details_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ConsultationsScreen extends StatefulWidget {
  const ConsultationsScreen({Key? key}) : super(key: key);

  @override
  State<ConsultationsScreen> createState() => _ConsultationsScreenState();
}

class _ConsultationsScreenState extends State<ConsultationsScreen> with SingleTickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  String _userRole = '';
  bool _isLoading = true;
  bool _isError = false;
  String _errorMessage = '';
  
  // Separate lists for current and history consultations
  List<ConsultationModel> _currentConsultations = [];
  List<ConsultationModel> _historyConsultations = [];
  
  // Tab controller
  late TabController _tabController;
  
  // Stream subscription for real-time updates
  StreamSubscription<QuerySnapshot>? _consultationsSubscription;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initializeScreen();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    _consultationsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeScreen() async {
    try {
      setState(() {
        _isLoading = true;
        _isError = false;
      });

      // Get user role
      final userRole = await _firebaseService.getUserRole();
      _userRole = userRole;

      // Set up real-time updates instead of one-time loading
      _setupRealTimeConsultations();

      // Save FCM token
      await _firebaseService.saveUserFCMToken();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isError = true;
        _errorMessage = e.toString();
      });
    }
  }

  void _setupRealTimeConsultations() {
    // Cancel any existing subscription
    _consultationsSubscription?.cancel();
    
    // Create a query based on user role
    Query query;
    if (_userRole == 'farmer') {
      query = _firestore
          .collection('consultations')
          .where('farmerId', isEqualTo: _firebaseService.currentUser!.uid)
          .orderBy('createdAt', descending: true);
    } else if (_userRole == 'agricultural_engineer') {
      query = _firestore
          .collection('consultations')
          .where('engineerId', isEqualTo: _firebaseService.currentUser!.uid)
          .orderBy('createdAt', descending: true);
    } else {
      // Default empty query if role is unknown
      query = _firestore.collection('consultations').limit(0);
    }
    
    // Listen to real-time updates
    _consultationsSubscription = query.snapshots().listen(
      (snapshot) {
        // Convert documents to ConsultationModel objects
        final allConsultations = snapshot.docs
            .map((doc) => ConsultationModel.fromJson(doc.data() as Map<String, dynamic>))
            .toList();
        
        // Separate consultations into current and history
        final current = allConsultations.where((consultation) => 
          consultation.status == ConsultationModel.STATUS_PENDING || 
          consultation.status == ConsultationModel.STATUS_IN_PROGRESS
        ).toList();
        
        final history = allConsultations.where((consultation) => 
          consultation.status == ConsultationModel.STATUS_COMPLETED || 
          consultation.status == ConsultationModel.STATUS_REJECTED
        ).toList();
        
        // Update state
        setState(() {
          _currentConsultations = current;
          _historyConsultations = history;
          _isLoading = false;
        });
      },
      onError: (error) {
        setState(() {
          _isError = true;
          _errorMessage = 'فشل في تحميل الاستشارات: $error';
          _isLoading = false;
        });
      }
    );
  }

  void _navigateToCreateConsultation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CreateConsultationScreen(),
      ),
    );

    // No need to refresh manually since we have real-time updates
  }

  void _navigateToConsultationDetails(ConsultationModel consultation) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultationDetailsScreen(
          consultationId: consultation.id,
        ),
      ),
    );
    
    // No need to refresh manually since we have real-time updates
  }

  @override
  Widget build(BuildContext context) {
    // Extract theme information from context
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final backgroundColor = isDarkMode ? Colors.grey[900] : Colors.grey[100];
    
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text('الاستشارات'),
        backgroundColor: primaryColor,
        elevation: 2,
        bottom: _isLoading || _isError ? null : TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'الاستشارات الحالية'),
            Tab(text: 'سجل الاستشارات'),
          ],
        ),
      ),
      body: _buildBody(isDarkMode, primaryColor),
      floatingActionButton: _userRole == 'farmer'
          ? FloatingActionButton(
              onPressed: _navigateToCreateConsultation,
              tooltip: 'إنشاء استشارة جديدة',
              backgroundColor: primaryColor,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }

  Widget _buildBody(bool isDarkMode, Color primaryColor) {
    if (_isLoading) {
      return AppLoader(
        message: 'جاري تحميل الاستشارات...',
        color: primaryColor,
      );
    }

    if (_isError) {
      return ErrorView(
        message: _errorMessage,
        onRetry: _initializeScreen,
        textColor: isDarkMode ? Colors.white : Colors.black87,
        buttonColor: primaryColor,
      );
    }

    // Use TabBarView to show current and history consultations
    return TabBarView(
      controller: _tabController,
      children: [
        // Current Consultations Tab
        _buildConsultationsList(_currentConsultations, true, isDarkMode, primaryColor),
        
        // History Consultations Tab
        _buildConsultationsList(_historyConsultations, false, isDarkMode, primaryColor),
      ],
    );
  }
  
  Widget _buildConsultationsList(
    List<ConsultationModel> consultations, 
    bool isCurrent, 
    bool isDarkMode, 
    Color primaryColor
  ) {
    if (consultations.isEmpty) {
      if (isCurrent && _userRole == 'farmer') {
        return EmptyState(
          message: 'لا توجد استشارات حالية. قم بإنشاء استشارة جديدة.',
          icon: Icons.question_answer,
          iconColor: isDarkMode ? Colors.white70 : Colors.grey[600],
          textColor: isDarkMode ? Colors.white : Colors.black87,
          action: ElevatedButton.icon(
            onPressed: _navigateToCreateConsultation,
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('إنشاء استشارة جديدة', style: TextStyle(color: Colors.white)),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              elevation: 4,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        );
      } else if (isCurrent) {
        return EmptyState(
          message: 'لا توجد استشارات حالية مخصصة لك.',
          icon: Icons.question_answer,
          iconColor: isDarkMode ? Colors.white70 : Colors.grey[600],
          textColor: isDarkMode ? Colors.white : Colors.black87,
        );
      } else {
        return EmptyState(
          message: 'لا يوجد سجل استشارات سابقة.',
          icon: Icons.history,
          iconColor: isDarkMode ? Colors.white70 : Colors.grey[600],
          textColor: isDarkMode ? Colors.white : Colors.black87,
        );
      }
    }

    return Container(
      color: isDarkMode ? Colors.grey[900] : Colors.grey[100],
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 80),
        itemCount: consultations.length,
        itemBuilder: (context, index) {
          final consultation = consultations[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ConsultationCard(
              consultation: consultation,
              onTap: () => _navigateToConsultationDetails(consultation),
              isFarmer: _userRole == 'farmer',
              isDarkMode: isDarkMode,
              primaryColor: primaryColor,
            ),
          );
        },
      ),
    );
  }
}