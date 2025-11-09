import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Creates the perforated / stamp-edge shape
class StampClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const double notchRadius = 3.5;      // size of the "bite"
    const double spacing = 8.0;          // distance between notches
    final path = Path();

    // outer rect
    path.addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    // make a path with small semicircles cut out
    final notchPath = Path();
    for (double x = 0; x < size.width; x += spacing) {
      notchPath.addOval(Rect.fromCircle(center: Offset(x, 0), radius: notchRadius));
      notchPath.addOval(Rect.fromCircle(center: Offset(x, size.height), radius: notchRadius));
    }
    for (double y = 0; y < size.height; y += spacing) {
      notchPath.addOval(Rect.fromCircle(center: Offset(0, y), radius: notchRadius));
      notchPath.addOval(Rect.fromCircle(center: Offset(size.width, y), radius: notchRadius));
    }

    // subtract the notches from the outer rectangle
    return Path.combine(PathOperation.difference, path, notchPath);
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}