import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// Rationale entry shown in UI before triggering Android 13–15 OS permission prompts.
class PermissionRationale {
  const PermissionRationale({
    required this.permission,
    required this.title,
    required this.explanation,
  });

  final Permission permission;
  final String title;
  final String explanation;
}

/// Manages runtime permissions cleanly for Android API 26–35 with zero background nagging.
class AndroidPermissionService {
  const AndroidPermissionService();

  static const List<PermissionRationale> requiredRationales = [
    PermissionRationale(
      permission: Permission.phone,
      title: 'Phone State & Dual-SIM Detection',
      explanation:
          'Detects when a call ends and reads active SIM slots so you can assign SMS and WhatsApp independently. No call audio is ever recorded.',
    ),
    PermissionRationale(
      permission: Permission.sms,
      title: 'Direct SMS Sending',
      explanation:
          'Sends your active contact card text directly from your chosen SIM using your daily safety limit—100% locally on your phone with no server.',
    ),
    PermissionRationale(
      permission: Permission.contacts,
      title: 'Blocklist & Saved Contacts Filter',
      explanation:
          'Checks whether a caller is saved in your phonebook when "Skip Saved Contacts" is turned on.',
    ),
    PermissionRationale(
      permission: Permission.notification,
      title: 'WhatsApp Follow-Up Alerts (Android 13+)',
      explanation:
          'Displays a one-tap alert when a call ends so you can deliver your pre-filled WhatsApp or WhatsApp Business card and image even from a locked screen.',
    ),
  ];

  /// Returns true if core call-end and SMS permissions are granted.
  Future<bool> hasCorePermissions() async {
    if (!Platform.isAndroid) return false;
    final phoneGranted = await Permission.phone.isGranted;
    final smsGranted = await Permission.sms.isGranted;
    return phoneGranted && smsGranted;
  }

  /// Requests all required Android runtime permissions and returns per-permission results.
  Future<Map<Permission, PermissionStatus>> requestAll() async {
    if (!Platform.isAndroid) return const {};
    return [
      Permission.phone,
      Permission.sms,
      Permission.contacts,
      Permission.notification,
    ].request();
  }

  /// Opens OS app settings if the user permanently denied any required permission.
  Future<bool> openSettingsIfDenied() => openAppSettings();
}
