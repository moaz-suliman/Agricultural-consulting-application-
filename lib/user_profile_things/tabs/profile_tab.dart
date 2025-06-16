import 'package:flutter/material.dart';

class ProfileTabs extends StatelessWidget {
  final TabController tabController;
  final Color primaryColor;

  const ProfileTabs({
    Key? key,
    required this.tabController,
    required this.primaryColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return TabBar(
      controller: tabController,
      indicatorColor: primaryColor,
      labelColor: primaryColor,
      unselectedLabelColor: Colors.grey,
      tabs: [
        Tab(
          icon: Icon(Icons.grid_on),
          text: 'المنشورات',
        ),
        Tab(
          icon: Icon(Icons.person),
          text: 'حول',
        ),
      ],
    );
  }
}