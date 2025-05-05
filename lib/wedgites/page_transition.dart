// Create a new file called page_transitions.dart
import 'package:flutter/material.dart';

class FadePageRoute<T> extends PageRoute<T> {
  final Widget child;
  
  FadePageRoute({required this.child})
    : super(fullscreenDialog: false);
    
  @override
  Color? get barrierColor => null;
  
  @override
  String? get barrierLabel => null;
  
  @override
  bool get maintainState => true;
  
  @override
  Duration get transitionDuration => const Duration(milliseconds: 500);
  
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child) {
    return FadeTransition(
      opacity: animation,
      child: child,
    );
  }
  
  @override
  Widget buildPage(BuildContext context, Animation<double> animation, 
    Animation<double> secondaryAnimation) {
    return child;
  }
}