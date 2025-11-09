import 'package:flutter/material.dart';

class TextStyles {
  static TextStyle HEADING_H1_BOLD = TextStyle(
    fontFamily: "SpaceGrotesk",
    fontSize: 28,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.03 * 28,
    color: Colors.white,
  );

  static TextStyle HEADING_H2_BOLD = TextStyle(
    fontFamily: "SpaceGrotesk",
    fontSize: 24,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.02 * 24,
    color: Colors.white
  );

  static TextStyle BODY_B2_REGULAR = TextStyle(
      fontFamily: "SpaceGrotesk",
      fontSize: 14,
      fontWeight: FontWeight.normal,
      letterSpacing: -0.00 * 24,
      color: Colors.white
  );
}
