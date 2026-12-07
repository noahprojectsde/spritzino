import 'dart:io';

import 'package:flutter/services.dart';

/// Verbindung zu den nativen Android-Teilen (Homescreen-Widgets,
/// Schnelleinstellungs-Kachel).
class NativeBridge {
  static const _ch = MethodChannel('spritzino/native');

  static Future<void> refreshWidgets() async {
    if (!Platform.isAndroid) return;
    try {
      await _ch.invokeMethod('refreshWidgets');
    } catch (_) {}
  }

  /// Fragt Android, das Widget auf den Homescreen zu legen (ab Android 8).
  static Future<bool> pinWidget({bool medium = true}) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _ch.invokeMethod<bool>(
              'pinWidget', {'kind': medium ? 'medium' : 'small'}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> addTile() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _ch.invokeMethod<bool>('addTile') ?? false;
    } catch (_) {
      return false;
    }
  }
}
