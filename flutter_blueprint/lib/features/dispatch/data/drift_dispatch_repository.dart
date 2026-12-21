import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/dispatch_models.dart';

/// Concrete 100% offline implementation of [DispatchStateRepository] backed by Drift SQLite.
/// Executes locally inside the phone with zero network or Firebase dependencies.
class DriftDispatchStateRepository implements DispatchStateRepository {
  DriftDispatchStateRepository(this._db);

  final AppDatabase _db;

  @override
  Future<DispatchSettingsSnapshot?> loadSettings() async {
    final row = await _db.getSettings();
    if (row == null) return null;

    return DispatchSettingsSnapshot(
      masterEnabled: row.masterEnabled,
      triggerIncoming: row.triggerIncoming,
      triggerOutgoing: row.triggerOutgoing,
      triggerMissed: row.triggerMissed,
      whatsappEnabled: row.whatsappEnabled,
      smsEnabled: row.smsEnabled,
      repeatGapDays: row.repeatGapDays,
      sendOnceEver: row.sendOnceEver,
      dailySmsCap: row.dailySmsCap,
      skipSavedContacts: row.skipSavedContacts,
      defaultCountryIso: row.defaultCountryIso,
      smsRoute: SmsSenderRoute(
        simSlot: row.smsSimSlot,
        subscriptionId: row.smsSimSubscriptionId,
        senderNumber: row.smsSenderNumber,
      ),
      whatsappRoute: WhatsappSenderRoute(
        simSlot: row.whatsappSimSlot,
        senderNumber: row.whatsappSenderNumber,
        cloudPhoneNumberId: row.whatsappPhoneNumberId,
        localAndroidPackage: row.whatsappLocalPackage,
        useLocalFallback: row.useAndroidLocalWhatsappFallback,
      ),
    );
  }

  @override
  Future<bool> isBlocked(String phoneE164) => _db.isBlocked(phoneE164);

  @override
  Future<PriorDispatchRecord?> getPriorDispatch(String phoneE164) async {
    final row = await _db.getDispatchRecord(phoneE164);
    if (row == null) return null;

    return PriorDispatchRecord(
      phoneE164: row.phoneE164,
      lastSentAtMs: row.lastSentAt,
      totalSentCount: row.totalSentCount,
      lastChannelsSent: row.lastChannelsSent,
    );
  }

  @override
  Future<int> getDailySmsSentCount(String dateKey) =>
      _db.getDailySmsCount(dateKey);

  @override
  Future<bool> acquireDebounceLock({
    required String phoneE164,
    required int nowMs,
    required String callSignature,
    required int windowMs,
  }) {
    return _db.acquireDebounceLock(
      phoneE164: phoneE164,
      nowMs: nowMs,
      callSignature: callSignature,
      windowMs: windowMs,
    );
  }

  /// Ensures a clean default local settings row exists on first app launch.
  Future<void> ensureDefaultSettings() async {
    final existing = await _db.getSettings();
    if (existing != null) return;

    await _db.upsertSettings(
      AutomationSettingsCacheCompanion.insert(
        userId: 'local_device',
        masterEnabled: const Value(false),
        triggerIncoming: const Value(true),
        triggerOutgoing: const Value(false),
        triggerMissed: const Value(true),
        whatsappEnabled: const Value(true),
        smsEnabled: const Value(true),
        useAndroidLocalWhatsappFallback: const Value(true),
        smsSimSlot: const Value(-1),
        whatsappSimSlot: const Value(-1),
        whatsappLocalPackage: const Value('com.whatsapp'),
        repeatGapDays: const Value(5),
        sendOnceEver: const Value(false),
        dailySmsCap: const Value(100),
        skipSavedContacts: const Value(false),
        defaultCountryIso: const Value('IN'),
        updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
  }
}
