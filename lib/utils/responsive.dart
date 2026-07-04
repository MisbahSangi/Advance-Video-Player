import 'dart:io';
import 'package:flutter/material.dart';

class Responsive {
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < 800 ||
        Platform.isAndroid ||
        Platform.isIOS;
  }

  static bool isDesktop(BuildContext context) {
    return !isMobile(context);
  }

  static double controlIconSize(BuildContext context) {
    return isMobile(context) ? 32.0 : 24.0;
  }

  static double controlBarHeight(BuildContext context) {
    return isMobile(context) ? 80.0 : 56.0;
  }

  static EdgeInsets controlBarPadding(BuildContext context) {
    return isMobile(context)
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 4);
  }

  static double fontSize(BuildContext context,
      {double desktop = 14, double mobile = 16}) {
    return isMobile(context) ? mobile : desktop;
  }
}
