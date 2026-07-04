import 'dart:io';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Adaptive dialog helper that shows a bottom sheet on mobile
/// and a scale-animated dialog on desktop.
class AdaptiveDialog {
  /// Show a dialog/bottom sheet with the appropriate style for the platform.
  ///
  /// On mobile (Android/iOS): shows as a draggable bottom sheet that can be
  /// swiped away, with rounded top corners and a drag handle.
  ///
  /// On desktop (Windows/Linux/macOS): shows as a centered scale-animated dialog.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    bool useRootNavigator = true,
    double initialChildSize = 0.7,
    double maxChildSize = 0.95,
    double minChildSize = 0.3,
    bool expand = false,
  }) {
    if (Platform.isAndroid || Platform.isIOS) {
      return _showMobileSheet<T>(
        context: context,
        builder: builder,
        initialChildSize: initialChildSize,
        maxChildSize: maxChildSize,
        minChildSize: minChildSize,
        useRootNavigator: useRootNavigator,
      );
    }
    return _showDesktopDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
    );
  }

  /// Full-screen variant for complex dialogs on mobile (equalizer, filters, etc.)
  static Future<T?> showFullScreen<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    if (Platform.isAndroid || Platform.isIOS) {
      return showGeneralDialog<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        barrierLabel: '',
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return SafeArea(
            child: Material(
              color: AppColors.dialog(context),
              child: Column(
                children: [
                  // Top bar with close button
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                  Expanded(child: builder(context)),
                ],
              ),
            ),
          );
        },
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.1),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            )),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      );
    }
    return _showDesktopDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
    );
  }

  static Future<T?> _showMobileSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required double initialChildSize,
    required double maxChildSize,
    required double minChildSize,
    required bool useRootNavigator,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: useRootNavigator,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: initialChildSize,
        maxChildSize: maxChildSize,
        minChildSize: minChildSize,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.dialog(context),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Drag handle
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey[600],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: builder(context),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static Future<T?> _showDesktopDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required bool barrierDismissible,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black38,
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeIn,
        );
        return ScaleTransition(
          scale: Tween<double>(begin: 0.8, end: 1.0).animate(curved),
          child: FadeTransition(
            opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOut),
            ),
            child: child,
          ),
        );
      },
    );
  }
}
