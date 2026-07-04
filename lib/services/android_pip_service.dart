import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AndroidPiPService {
  static final AndroidPiPService instance = AndroidPiPService._();
  AndroidPiPService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.video_player_app/pip');

  /// Enter PiP mode on Android
  Future<bool> enterPiP({int width = 16, int height = 9}) async {
    if (!Platform.isAndroid) return false;

    try {
      final result = await _channel.invokeMethod('enterPiP', {
        'width': width,
        'height': height,
      });
      return result == true;
    } catch (e) {
      debugPrint('Failed to enter PiP: $e');
      return false;
    }
  }

  /// Check if PiP is supported
  Future<bool> isPiPSupported() async {
    if (!Platform.isAndroid) return false;

    try {
      final result = await _channel.invokeMethod('isPiPSupported');
      return result == true;
    } catch (e) {
      return false;
    }
  }
}
