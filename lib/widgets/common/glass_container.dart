import 'dart:ui';
import 'package:flutter/material.dart';

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final double borderRadius;
  final double blur;
  final Color? backgroundColor;
  final EdgeInsets?  padding;
  final EdgeInsets? margin;
  final bool showBorder;

  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this. height,
    this.borderRadius = 16,
    this. blur = 10,
    this. backgroundColor,
    this.padding,
    this.margin,
    this. showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: backgroundColor ??  Colors.black. withValues(alpha:0.5),
              borderRadius: BorderRadius.circular(borderRadius),
              border: showBorder
                  ? Border.all(
                color: Colors.white. withValues(alpha:0.1),
                width: 1,
              )
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}