/// Call directions supported by the post-call automation rules.
enum CallDirection {
  incoming,
  outgoing,
  missed,
}

/// Terminal and intermediate dispatch statuses written to `dispatch_history_log`.
enum DispatchStatus {
  sent('SENT'),
  partialSent('PARTIAL_SENT'),
  skippedMasterOff('SKIPPED_MASTER_OFF'),
  skippedTriggerDisabled('SKIPPED_TRIGGER_DISABLED'),
  skippedInvalidNumber('SKIPPED_INVALID_NUMBER'),
  skippedBlocked('SKIPPED_BLOCKED'),
  skippedSavedContact('SKIPPED_SAVED_CONTACT'),
  skippedAlreadySent('SKIPPED_ALREADY_SENT'),
  skippedCooldown('SKIPPED_COOLDOWN'),
  skippedDailyLimit('SKIPPED_DAILY_LIMIT'),
  skippedDebounce('SKIPPED_DEBOUNCE'),
  skippedNoChannel('SKIPPED_NO_CHANNEL'),
  failed('FAILED');

  const DispatchStatus(this.code);
  final String code;
}

/// Independent sender-line configuration for standard SMS dispatch.
class SmsSenderRoute {
  const SmsSenderRoute({
    required this.simSlot,
    this.subscriptionId,
    this.senderNumber,
  });

  /// -1 = System Default SIM, 0 = SIM 1, 1 = SIM 2.
  final int simSlot;

  /// Android SubscriptionManager subscriptionId passed to `SmsManager.createForSubscriptionId`.
  final int? subscriptionId;

  /// Optional E.164 display/sender number associated with the selected SIM slot.
  final String? senderNumber;

  String get displayLabel {
    if (simSlot == -1) return 'Default SIM';
    final slotName = 'SIM ${simSlot + 1}';
    return senderNumber != null ? '$slotName ($senderNumber)' : slotName;
  }
}

/// Independent sender-line configuration for WhatsApp dispatch.
class WhatsappSenderRoute {
  const WhatsappSenderRoute({
    required this.simSlot,
    this.senderNumber,
    this.cloudPhoneNumberId,
    this.localAndroidPackage = 'com.whatsapp',
    this.useLocalFallback = false,
  });

  /// -1 = System Default line, 0 = SIM 1 / Business Line 1, 1 = SIM 2 / Business Line 2.
  final int simSlot;

  /// Optional E.164 WhatsApp sender number tied to this line.
  final String? senderNumber;

  /// Meta WhatsApp Business Cloud API `phone_number_id` used by Firebase Cloud Functions.
  final String? cloudPhoneNumberId;

  /// Android local-fallback target package (`com.whatsapp` or `com.whatsapp.w4b`).
  final String localAndroidPackage;

  /// Explicitly isolated behind a Play Store policy warning flag.
  final bool useLocalFallback;

  String get displayLabel {
    if (simSlot == -1) return 'Default WhatsApp Line';
    final slotName = 'SIM ${simSlot + 1}';
    return senderNumber != null ? '$slotName ($senderNumber)' : slotName;
  }
}

/// Snapshot of user settings passed into [DispatchDecisionEngine].
class DispatchSettingsSnapshot {
  const DispatchSettingsSnapshot({
    required this.masterEnabled,
    required this.triggerIncoming,
    required this.triggerOutgoing,
    required this.triggerMissed,
    required this.whatsappEnabled,
    required this.smsEnabled,
    required this.repeatGapDays,
    required this.sendOnceEver,
    required this.dailySmsCap,
    required this.skipSavedContacts,
    required this.defaultCountryIso,
    required this.smsRoute,
    required this.whatsappRoute,
  });

  final bool masterEnabled;
  final bool triggerIncoming;
  final bool triggerOutgoing;
  final bool triggerMissed;
  final bool whatsappEnabled;
  final bool smsEnabled;
  final int repeatGapDays;
  final bool sendOnceEver;
  final int dailySmsCap;
  final bool skipSavedContacts;
  final String defaultCountryIso;

  /// Independent SIM / line selection for standard SMS.
  final SmsSenderRoute smsRoute;

  /// Independent SIM / line selection for WhatsApp.
  final WhatsappSenderRoute whatsappRoute;
}

/// Incoming call-end event emitted by Android BroadcastReceiver / iOS CallKit / VoIP webhook.
class IncomingCallEvent {
  const IncomingCallEvent({
    required this.rawPhoneNumber,
    required this.direction,
    required this.endedAtUtcMs,
    this.isSavedContact = false,
  });

  final String? rawPhoneNumber;
  final CallDirection direction;
  final int endedAtUtcMs;
  final bool isSavedContact;
}

/// Final deterministic output of [DispatchDecisionEngine.evaluate].
class DispatchDecision {
  const DispatchDecision({
    required this.shouldDispatch,
    required this.status,
    required this.reason,
    this.phoneE164,
    this.sendWhatsApp = false,
    this.sendSms = false,
    this.smsSkippedDueToCap = false,
    this.smsRoute,
    this.whatsappRoute,
    this.isFirstDispatchForNumber = false,
  });

  final bool shouldDispatch;
  final DispatchStatus status;
  final String reason;
  final String? phoneE164;
  final bool sendWhatsApp;
  final bool sendSms;
  final bool smsSkippedDueToCap;
  final SmsSenderRoute? smsRoute;
  final WhatsappSenderRoute? whatsappRoute;
  final bool isFirstDispatchForNumber;

  List<String> get plannedChannels => [
        if (sendWhatsApp) 'whatsapp',
        if (sendSms) 'sms',
      ];
}

/// Minimal state-store interface enabling pure unit testing without a real SQLite file.
abstract interface class DispatchStateRepository {
  Future<DispatchSettingsSnapshot?> loadSettings();
  Future<bool> isBlocked(String phoneE164);
  Future<PriorDispatchRecord?> getPriorDispatch(String phoneE164);
  Future<int> getDailySmsSentCount(String dateKey);
  Future<bool> acquireDebounceLock({
    required String phoneE164,
    required int nowMs,
    required String callSignature,
    required int windowMs,
  });
}

/// Lightweight mirror of Drift's `ContactDispatchRecord`.
class PriorDispatchRecord {
  const PriorDispatchRecord({
    required this.phoneE164,
    required this.lastSentAtMs,
    required this.totalSentCount,
    required this.lastChannelsSent,
  });

  final String phoneE164;
  final int lastSentAtMs;
  final int totalSentCount;
  final String lastChannelsSent;
}
