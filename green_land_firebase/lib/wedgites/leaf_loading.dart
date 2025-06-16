import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class PlantLoadingIndicator extends StatelessWidget {
  final double width;
  final double height;
  final bool repeat;

  const PlantLoadingIndicator({
    Key? key,
    this.width = 150,
    this.height = 150,
    this.repeat = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      'assets/animations/plant_loading.json', // Make sure this matches your file name
      width: width,
      height: height,
      repeat: repeat,
      fit: BoxFit.contain,
    );
  }
}