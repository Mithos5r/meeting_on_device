import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the platform's settings page for this app.
///
/// Microphone permission itself is handled by the `record` package
/// (`AudioRecorder.hasPermission()`), which requests it correctly on iOS,
/// Android AND macOS — `permission_handler` has no macOS implementation at
/// all (permission_handler_apple ships iOS only), so it must not be used to
/// gate or request the mic.
class PermissionService {
  static final PermissionService instance = PermissionService._();
  PermissionService._();

  Future<void> openSettings() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      // permission_handler cannot open settings on macOS — open the
      // Privacy & Security > Microphone pane directly.
      final url = Uri.parse(
        'x-apple.systempreferences:com.apple.preference.security'
        '?Privacy_Microphone',
      );
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      }
      return;
    }
    await openAppSettings();
  }
}
