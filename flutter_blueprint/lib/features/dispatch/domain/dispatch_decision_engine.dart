import '../../../core/utils/phone_normalizer.dart';
import 'dispatch_models.dart';

/// Deterministic, side-effect-minimal decision engine implementing the exact
/// 7-step anti-spam post-call messaging algorithm and independent SIM routing.
class DispatchDecisionEngine {
  DispatchDecisionEngine({
    required DispatchStateRepository repository,
    PhoneNormalizer phoneNormalizer = const PhoneNormalizer(),
    this.debounceWindowMs = 30000,
  })  : _repository = repository,
        _phoneNormalizer = phoneNormalizer;

  static const int msPerDay = 86400000;

  final DispatchStateRepository _repository;
  final PhoneNormalizer _phoneNormalizer;
  final int debounceWindowMs;

  /// Evaluates a call-end event against cached settings, debounce lock, blocklist,
  /// saved-contact policy, `contact_dispatch_log` cooldown interval, and daily SMS cap.
  Future<DispatchDecision> evaluate(IncomingCallEvent event) async {
    final settings = await _repository.loadSettings();

    // 1. Master Automation Switch check
    if (settings == null || !settings.masterEnabled) {
      return const DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedMasterOff,
        reason: 'Master automation switch is OFF.',
      );
    }

    // 2. Call direction trigger check
    if (!_isDirectionEnabled(settings, event.direction)) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedTriggerDisabled,
        reason: 'Trigger disabled for ${event.direction.name} calls.',
      );
    }

    // 3. E.164 normalization (rejects unknown, private, withheld, shortcodes)
    final phoneE164 = _phoneNormalizer.normalizeToE164(
      event.rawPhoneNumber,
      defaultCountryIso: settings.defaultCountryIso,
    );
    if (phoneE164 == null) {
      return const DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedInvalidNumber,
        reason: 'Caller number is unknown, private, or not a valid E.164 number.',
      );
    }

    // 4. Idempotency / 30-second debounce lock
    final signature = '${event.direction.name}:${event.endedAtUtcMs ~/ debounceWindowMs}';
    final lockAcquired = await _repository.acquireDebounceLock(
      phoneE164: phoneE164,
      nowMs: event.endedAtUtcMs,
      callSignature: signature,
      windowMs: debounceWindowMs,
    );
    if (!lockAcquired) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedDebounce,
        phoneE164: phoneE164,
        reason: 'Duplicate call-end callback ignored within ${debounceWindowMs ~/ 1000}s window.',
      );
    }

    // 5. Blocklist check & optional "Skip Saved Contacts"
    if (await _repository.isBlocked(phoneE164)) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedBlocked,
        phoneE164: phoneE164,
        reason: 'Caller is in the blocklist.',
      );
    }

    if (settings.skipSavedContacts && event.isSavedContact) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedSavedContact,
        phoneE164: phoneE164,
        reason: 'Skip Saved Contacts is enabled for this caller.',
      );
    }

    // 6. Anti-spam cooldown check against `contact_dispatch_log`
    final prior = await _repository.getPriorDispatch(phoneE164);
    final bool isFirstDispatch = prior == null;

    if (prior != null) {
      if (settings.sendOnceEver) {
        return DispatchDecision(
          shouldDispatch: false,
          status: DispatchStatus.skippedAlreadySent,
          phoneE164: phoneE164,
          reason: 'Send Only Once Ever is enabled and this number was already messaged.',
        );
      }

      final requiredGapMs = settings.repeatGapDays * msPerDay;
      final elapsedMs = event.endedAtUtcMs - prior.lastSentAtMs;

      if (elapsedMs < requiredGapMs) {
        final remainingDays = (requiredGapMs - elapsedMs) / msPerDay;
        return DispatchDecision(
          shouldDispatch: false,
          status: DispatchStatus.skippedCooldown,
          phoneE164: phoneE164,
          reason:
              'Cooldown active: ${remainingDays.toStringAsFixed(1)} day(s) remaining of ${settings.repeatGapDays}d gap.',
        );
      }
    }

    // 7. Channel eligibility + daily SMS safety cap + independent SIM routing
    if (!settings.whatsappEnabled && !settings.smsEnabled) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedNoChannel,
        phoneE164: phoneE164,
        reason: 'Both WhatsApp and SMS channels are turned OFF.',
      );
    }

    final bool sendWhatsApp = settings.whatsappEnabled;
    bool sendSms = settings.smsEnabled;
    bool smsSkippedDueToCap = false;

    if (sendSms) {
      final dateKey = formatUtcDateKey(event.endedAtUtcMs);
      final sentToday = await _repository.getDailySmsSentCount(dateKey);
      if (sentToday >= settings.dailySmsCap) {
        sendSms = false;
        smsSkippedDueToCap = true;
      }
    }

    if (!sendWhatsApp && !sendSms) {
      return DispatchDecision(
        shouldDispatch: false,
        status: DispatchStatus.skippedDailyLimit,
        phoneE164: phoneE164,
        smsSkippedDueToCap: true,
        reason: 'Daily SMS safety cap (${settings.dailySmsCap}) reached and WhatsApp is OFF.',
      );
    }

    final status = smsSkippedDueToCap
        ? DispatchStatus.partialSent
        : DispatchStatus.sent;

    final reason = smsSkippedDueToCap
        ? 'WhatsApp approved via ${settings.whatsappRoute.displayLabel}; SMS skipped due to daily cap (${settings.dailySmsCap}).'
        : _buildApprovedReason(
            isFirstDispatch: isFirstDispatch,
            sendWhatsApp: sendWhatsApp,
            sendSms: sendSms,
            smsRoute: settings.smsRoute,
            whatsappRoute: settings.whatsappRoute,
          );

    return DispatchDecision(
      shouldDispatch: true,
      status: status,
      phoneE164: phoneE164,
      reason: reason,
      sendWhatsApp: sendWhatsApp,
      sendSms: sendSms,
      smsSkippedDueToCap: smsSkippedDueToCap,
      smsRoute: sendSms ? settings.smsRoute : null,
      whatsappRoute: sendWhatsApp ? settings.whatsappRoute : null,
      isFirstDispatchForNumber: isFirstDispatch,
    );
  }

  bool _isDirectionEnabled(
    DispatchSettingsSnapshot settings,
    CallDirection direction,
  ) {
    return switch (direction) {
      CallDirection.incoming => settings.triggerIncoming,
      CallDirection.outgoing => settings.triggerOutgoing,
      CallDirection.missed => settings.triggerMissed,
    };
  }

  String _buildApprovedReason({
    required bool isFirstDispatch,
    required bool sendWhatsApp,
    required bool sendSms,
    required SmsSenderRoute smsRoute,
    required WhatsappSenderRoute whatsappRoute,
  }) {
    final prefix = isFirstDispatch
        ? 'New caller approved.'
        : 'Cooldown satisfied; repeat follow-up approved.';
    final channels = <String>[
      if (sendWhatsApp) 'WhatsApp via ${whatsappRoute.displayLabel}',
      if (sendSms) 'SMS via ${smsRoute.displayLabel}',
    ];
    return '$prefix Dispatch: ${channels.join(' + ')}.';
  }

  /// Formats UTC epoch milliseconds into `YYYY-MM-DD` for `daily_sms_counter`.
  static String formatUtcDateKey(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
