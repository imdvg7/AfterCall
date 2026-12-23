import 'dart:convert';

import 'package:flutter/services.dart';

/// Represents a physical or eSIM slot discovered on Android.
class DeviceSimInfo {
  const DeviceSimInfo({
    required this.simSlot,
    required this.subscriptionId,
    required this.carrierName,
    required this.displayName,
    this.phoneNumber,
  });

  final int simSlot;
  final int subscriptionId;
  final String carrierName;
  final String displayName;
  final String? phoneNumber;

  String get label {
    final slotTitle = 'SIM ${simSlot + 1} · $displayName';
    return phoneNumber != null ? '$slotTitle ($phoneNumber)' : slotTitle;
  }

  factory DeviceSimInfo.fromMap(Map<Object?, Object?> map) {
    return DeviceSimInfo(
      simSlot: (map['simSlot'] as int?) ?? 0,
      subscriptionId: (map['subscriptionId'] as int?) ?? -1,
      carrierName: (map['carrierName'] as String?) ?? 'Carrier',
      displayName: (map['displayName'] as String?) ?? 'SIM',
      phoneNumber: map['phoneNumber'] as String?,
    );
  }
}

/// Dart 3 MethodChannel bridge to Android's native dual-SIM & offline worker layer.
class NativeCallChannel {
  NativeCallChannel({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'com.aftercall.mobile/native_bridge';
  final MethodChannel _channel;

  /// Lists active SIM slots so Settings can independently assign SMS & WhatsApp lines.
  Future<List<DeviceSimInfo>> getActiveSims() async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('getActiveSims');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(DeviceSimInfo.fromMap)
          .where((sim) => sim.simSlot >= 0)
          .toList(growable: false);
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  /// Mirrors Drift SQLite settings, active text/image asset paths, and blocklist
  /// to Android's private SharedPreferences so `WorkManager` runs offline when the app is closed.
  Future<bool> syncOfflineConfig(Map<String, Object?> configPayload) async {
    final encoded = jsonEncode(configPayload);
    final ok = await _channel.invokeMethod<bool>(
      'syncOfflineConfig',
      {'configJson': encoded},
    );
    return ok ?? false;
  }

  /// Sends a text SMS directly through the chosen SIM slot / subscriptionId.
  Future<void> sendSms({
    required String phoneE164,
    required String body,
    required int simSlot,
    int? subscriptionId,
  }) async {
    await _channel.invokeMethod<Map<Object?, Object?>>('sendSms', {
      'phoneE164': phoneE164,
      'body': body,
      'simSlot': simSlot,
      'subscriptionId': subscriptionId,
    });
  }

  /// Opens WhatsApp (`com.whatsapp`) or WhatsApp Business (`com.whatsapp.w4b`) directly.
  Future<bool> openWhatsAppLocal({
    required String phoneE164,
    required String text,
    String? localImagePath,
    String packageName = 'com.whatsapp',
  }) async {
    final ok = await _channel.invokeMethod<bool>('openWhatsAppLocal', {
      'phoneE164': phoneE164,
      'text': text,
      'imagePath': localImagePath,
      'packageName': packageName,
    });
    return ok ?? false;
  }

  /// Drains background call-event audit rows recorded while Flutter was closed.
  Future<List<Map<String, Object?>>> consumePendingEvents() async {
    try {
      final raw = await _channel.invokeMethod<String>('consumePendingEvents');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) return const [];
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList(growable: false);
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    } on FormatException {
      return const [];
    }
  }

  /// Clears native cooldown mirrors when the user taps Reset History / Clear Data.
  Future<void> resetLocalCooldownCache() async {
    await _channel.invokeMethod<bool>('resetLocalCooldownCache');
  }

  /// Checks whether the opt-in WhatsApp Auto-Send AccessibilityService is enabled.
  Future<bool> isWhatsAppAutoSendEnabled() async {
    try {
      final ok = await _channel.invokeMethod<bool>('isWhatsAppAutoSendEnabled');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android Accessibility Settings so the user can toggle AfterCall WhatsApp Auto-Send.
  Future<bool> openAccessibilitySettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openAccessibilitySettings');
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
