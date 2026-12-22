import 'package:drift/drift.dart';

/// Singleton local cache of the authenticated user's automation preferences.
/// Always read synchronously inside background call triggers (zero network lag).
class AutomationSettingsCache extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();

  TextColumn get userId => text()();
  BoolColumn get masterEnabled => boolean().withDefault(const Constant(false))();

  // Trigger call directions
  BoolColumn get triggerIncoming => boolean().withDefault(const Constant(true))();
  BoolColumn get triggerOutgoing => boolean().withDefault(const Constant(false))();
  BoolColumn get triggerMissed => boolean().withDefault(const Constant(true))();

  // Delivery channels
  BoolColumn get whatsappEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get smsEnabled => boolean().withDefault(const Constant(true))();

  /// Android-only local fallback sender flag (isolated behind explicit warning).
  BoolColumn get useAndroidLocalWhatsappFallback =>
      boolean().withDefault(const Constant(false))();

  // Independent SIM / Sender Line Selection for Auto SMS
  /// -1 = system default SIM, 0 = SIM 1, 1 = SIM 2.
  IntColumn get smsSimSlot => integer()
      .withDefault(const Constant(-1))
      .check(const CustomExpression<bool>('sms_sim_slot BETWEEN -1 AND 1'))();

  /// Android SubscriptionManager subscriptionId for the selected SMS SIM.
  IntColumn get smsSimSubscriptionId => integer().nullable()();

  /// Optional display/sender phone number (E.164) tied to the selected SMS SIM.
  TextColumn get smsSenderNumber => text().nullable()();

  // Independent SIM / Sender Line Selection for Auto WhatsApp
  /// -1 = system default line, 0 = SIM 1 / Business Line 1, 1 = SIM 2 / Business Line 2.
  IntColumn get whatsappSimSlot => integer()
      .withDefault(const Constant(-1))
      .check(const CustomExpression<bool>('whatsapp_sim_slot BETWEEN -1 AND 1'))();

  /// Optional display/sender WhatsApp number (E.164) mapped to this line.
  TextColumn get whatsappSenderNumber => text().nullable()();

  /// WhatsApp Business Cloud API phone_number_id bound to the selected sender line.
  TextColumn get whatsappPhoneNumberId => text().nullable()();

  /// Android local-fallback target app package: 'com.whatsapp' | 'com.whatsapp.w4b'
  TextColumn get whatsappLocalPackage =>
      text().withDefault(const Constant('com.whatsapp'))();

  // Anti-spam repeat message controls
  IntColumn get repeatGapDays => integer()
      .withDefault(const Constant(5))
      .check(const CustomExpression<bool>('repeat_gap_days BETWEEN 0 AND 365'))();
  BoolColumn get sendOnceEver => boolean().withDefault(const Constant(false))();

  // Daily SMS safety cap
  IntColumn get dailySmsCap => integer()
      .withDefault(const Constant(100))
      .check(const CustomExpression<bool>('daily_sms_cap BETWEEN 1 AND 1000'))();

  // Contacts filtering
  BoolColumn get skipSavedContacts => boolean().withDefault(const Constant(false))();
  TextColumn get defaultCountryIso =>
      text().withLength(min: 2, max: 2).withDefault(const Constant('IN'))();

  /// UTC epoch milliseconds of the last Firestore sync.
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Locally cached message assets (Text Card, Card Image, Business Link).
/// Images store both the remote Firebase Storage path and the local compressed file path.
@TableIndex(name: 'idx_assets_active_type', columns: {#isActive, #type, #sortOrder})
class MessageAssets extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();

  /// One of: 'text_card' | 'card_image' | 'business_link'
  TextColumn get type => text()();
  TextColumn get title => text().withLength(min: 1, max: 80)();

  /// Body text for 'text_card' assets.
  TextColumn get textBody => text().nullable()();

  /// HTTPS URL for 'business_link' assets (or public/signed download URL for SMS fallback).
  TextColumn get url => text().nullable()();

  /// Remote Firebase Storage path & local cached path for 'card_image' assets (<= 500 KB).
  TextColumn get storagePath => text().nullable()();
  TextColumn get localFilePath => text().nullable()();
  IntColumn get fileSizeBytes => integer().nullable()();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  BoolColumn get pendingSync => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Phone numbers explicitly excluded from automated post-call messaging.
class BlocklistEntries extends Table {
  /// Normalized E.164 format (e.g., +919876543210).
  TextColumn get phoneE164 => text()();
  TextColumn get label => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  IntColumn get addedAtMs => integer()();
  BoolColumn get pendingSync => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {phoneE164};
}

/// Core anti-spam cooldown ledger required by the Repeat Message Control algorithm.
/// Exact required columns:
///   - phone_e164 (PRIMARY KEY)
///   - last_sent_at (UTC epoch ms)
///   - last_channels_sent (comma-separated, e.g. 'whatsapp,sms')
///   - total_sent_count
@DataClassName('ContactDispatchRecord')
@TableIndex(name: 'idx_contact_dispatch_last_sent', columns: {#lastSentAt})
class ContactDispatchLog extends Table {
  @override
  String get tableName => 'contact_dispatch_log';

  TextColumn get phoneE164 => text().named('phone_e164')();
  IntColumn get lastSentAt => integer().named('last_sent_at')();
  TextColumn get lastChannelsSent => text().named('last_channels_sent')();
  IntColumn get totalSentCount =>
      integer().named('total_sent_count').withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {phoneE164};
}

/// Append-only local audit trail powers Home screen Recent Activity & stats.
@TableIndex(name: 'idx_history_occurred', columns: {#occurredAtMs})
@TableIndex(name: 'idx_history_status_time', columns: {#status, #occurredAtMs})
class DispatchHistoryLog extends Table {
  TextColumn get id => text()();
  TextColumn get phoneE164 => text()();

  /// 'incoming' | 'outgoing' | 'missed'
  TextColumn get callDirection => text()();

  /// e.g. 'SENT', 'PARTIAL_SENT', 'SKIPPED_COOLDOWN', 'SKIPPED_BLOCKED', 'SKIPPED_DAILY_LIMIT'
  TextColumn get status => text()();

  /// Comma-separated channels attempted (e.g. 'whatsapp,sms').
  TextColumn get channelsAttempted => text().withDefault(const Constant(''))();

  /// Optional human-readable reason (e.g. 'Cooldown active: 3.4 days remaining').
  TextColumn get detailMessage => text().nullable()();

  IntColumn get occurredAtMs => integer()();
  BoolColumn get syncedToCloud => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Atomic daily SMS counter keyed by UTC or local calendar date (YYYY-MM-DD).
class DailySmsCounter extends Table {
  TextColumn get dateKey => text().withLength(min: 10, max: 10)();
  IntColumn get sentCount => integer().withDefault(const Constant(0))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {dateKey};
}

/// Idempotency/debounce lock table preventing duplicate dispatches for the same
/// call-state transition (e.g. duplicate PHONE_STATE IDLE broadcasts within 30s).
class DebounceLocks extends Table {
  TextColumn get phoneE164 => text()();
  IntColumn get lastEventAtMs => integer()();
  TextColumn get callSignature => text()();

  @override
  Set<Column> get primaryKey => {phoneE164};
}
