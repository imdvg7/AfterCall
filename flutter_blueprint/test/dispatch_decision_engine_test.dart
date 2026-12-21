import 'package:aftercall_mobile/core/utils/phone_normalizer.dart';
import 'package:aftercall_mobile/features/dispatch/domain/dispatch_decision_engine.dart';
import 'package:aftercall_mobile/features/dispatch/domain/dispatch_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDispatchStateRepository extends Mock
    implements DispatchStateRepository {}

void main() {
  late MockDispatchStateRepository repo;
  late DispatchDecisionEngine engine;

  const baseTimeMs = 1766320000000; // Fixed UTC anchor timestamp
  const validCaller = '+919876543210';

  DispatchSettingsSnapshot buildSettings({
    bool masterEnabled = true,
    bool triggerIncoming = true,
    bool triggerOutgoing = false,
    bool triggerMissed = true,
    bool whatsappEnabled = true,
    bool smsEnabled = true,
    int repeatGapDays = 5,
    bool sendOnceEver = false,
    int dailySmsCap = 100,
    bool skipSavedContacts = false,
    String defaultCountryIso = 'IN',
    SmsSenderRoute smsRoute = const SmsSenderRoute(
      simSlot: 0,
      subscriptionId: 11,
      senderNumber: '+919820100001',
    ),
    WhatsappSenderRoute whatsappRoute = const WhatsappSenderRoute(
      simSlot: 1,
      senderNumber: '+919820100002',
      cloudPhoneNumberId: '109283746501928',
      localAndroidPackage: 'com.whatsapp.w4b',
    ),
  }) {
    return DispatchSettingsSnapshot(
      masterEnabled: masterEnabled,
      triggerIncoming: triggerIncoming,
      triggerOutgoing: triggerOutgoing,
      triggerMissed: triggerMissed,
      whatsappEnabled: whatsappEnabled,
      smsEnabled: smsEnabled,
      repeatGapDays: repeatGapDays,
      sendOnceEver: sendOnceEver,
      dailySmsCap: dailySmsCap,
      skipSavedContacts: skipSavedContacts,
      defaultCountryIso: defaultCountryIso,
      smsRoute: smsRoute,
      whatsappRoute: whatsappRoute,
    );
  }

  void stubClearDefaults({
    DispatchSettingsSnapshot? settings,
    bool blocked = false,
    bool lockAcquired = true,
    PriorDispatchRecord? prior,
    int smsSentToday = 10,
  }) {
    when(() => repo.loadSettings()).thenAnswer(
      (_) async => settings ?? buildSettings(),
    );
    when(
      () => repo.acquireDebounceLock(
        phoneE164: any(named: 'phoneE164'),
        nowMs: any(named: 'nowMs'),
        callSignature: any(named: 'callSignature'),
        windowMs: any(named: 'windowMs'),
      ),
    ).thenAnswer((_) async => lockAcquired);
    when(() => repo.isBlocked(any())).thenAnswer((_) async => blocked);
    when(() => repo.getPriorDispatch(any())).thenAnswer((_) async => prior);
    when(() => repo.getDailySmsSentCount(any()))
        .thenAnswer((_) async => smsSentToday);
  }

  setUp(() {
    repo = MockDispatchStateRepository();
    engine = DispatchDecisionEngine(repository: repo);
  });

  group('PhoneNormalizer', () {
    const normalizer = PhoneNormalizer();

    test('normalizes local 10-digit Indian number to strict E.164', () {
      expect(normalizer.normalizeToE164('98765 43210'), equals('+919876543210'));
    });

    test('rejects private, unknown, shortcode, and alphanumeric IDs', () {
      expect(normalizer.normalizeToE164(null), isNull);
      expect(normalizer.normalizeToE164(''), isNull);
      expect(normalizer.normalizeToE164('Private'), isNull);
      expect(normalizer.normalizeToE164('unknown'), isNull);
      expect(normalizer.normalizeToE164('112'), isNull);
      expect(normalizer.normalizeToE164('56767'), isNull);
      expect(normalizer.normalizeToE164('VM-HDFCBK'), isNull);
    });
  });

  group('DispatchDecisionEngine - Guards', () {
    test('aborts when Master Automation switch is OFF', () async {
      stubClearDefaults(settings: buildSettings(masterEnabled: false));

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedMasterOff);
      verifyNever(() => repo.isBlocked(any()));
    });

    test('aborts when call direction trigger is disabled', () async {
      stubClearDefaults(settings: buildSettings(triggerOutgoing: false));

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.outgoing,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedTriggerDisabled);
    });

    test('aborts for unknown or shortcode caller numbers', () async {
      stubClearDefaults();

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: '121',
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedInvalidNumber);
    });

    test('ignores duplicate OS callback within 30s debounce window', () async {
      stubClearDefaults(lockAcquired: false);

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedDebounce);
    });

    test('skips callers present in blocklist_entries', () async {
      stubClearDefaults(blocked: true);

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedBlocked);
    });

    test('skips saved contacts when skipSavedContacts is ON', () async {
      stubClearDefaults(settings: buildSettings(skipSavedContacts: true));

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
          isSavedContact: true,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedSavedContact);
    });
  });

  group('DispatchDecisionEngine - Anti-Spam Repeat Gap Control', () {
    test('Case A: approves new number immediately and flags first dispatch', () async {
      stubClearDefaults(prior: null);

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isTrue);
      expect(decision.status, DispatchStatus.sent);
      expect(decision.isFirstDispatchForNumber, isTrue);
      expect(decision.plannedChannels, equals(['whatsapp', 'sms']));
    });

    test('Case B1: aborts with SKIPPED_ALREADY_SENT when sendOnceEver is ON', () async {
      stubClearDefaults(
        settings: buildSettings(sendOnceEver: true),
        prior: const PriorDispatchRecord(
          phoneE164: validCaller,
          lastSentAtMs: baseTimeMs - (365 * DispatchDecisionEngine.msPerDay),
          totalSentCount: 1,
          lastChannelsSent: 'whatsapp,sms',
        ),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.missed,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedAlreadySent);
    });

    test('Case B2: skips when elapsed time is just under repeatGapDays', () async {
      const almostFiveDaysMs = (5 * DispatchDecisionEngine.msPerDay) - 1000;
      stubClearDefaults(
        settings: buildSettings(repeatGapDays: 5),
        prior: const PriorDispatchRecord(
          phoneE164: validCaller,
          lastSentAtMs: baseTimeMs - almostFiveDaysMs,
          totalSentCount: 1,
          lastChannelsSent: 'whatsapp,sms',
        ),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedCooldown);
    });

    test('Case B3: approves when elapsed time equals exact repeatGapDays boundary', () async {
      const exactFiveDaysMs = 5 * DispatchDecisionEngine.msPerDay;
      stubClearDefaults(
        settings: buildSettings(repeatGapDays: 5),
        prior: const PriorDispatchRecord(
          phoneE164: validCaller,
          lastSentAtMs: baseTimeMs - exactFiveDaysMs,
          totalSentCount: 2,
          lastChannelsSent: 'whatsapp,sms',
        ),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isTrue);
      expect(decision.status, DispatchStatus.sent);
      expect(decision.isFirstDispatchForNumber, isFalse);
    });

    test('Case B4: repeatGapDays = 0 allows repeat dispatch immediately', () async {
      stubClearDefaults(
        settings: buildSettings(repeatGapDays: 0),
        prior: const PriorDispatchRecord(
          phoneE164: validCaller,
          lastSentAtMs: baseTimeMs - 60000,
          totalSentCount: 3,
          lastChannelsSent: 'sms',
        ),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isTrue);
      expect(decision.status, DispatchStatus.sent);
    });
  });

  group('DispatchDecisionEngine - Daily SMS Cap & Independent SIM Routing', () {
    test('routes Auto SMS to SIM 1 and Auto WhatsApp to SIM 2 independently', () async {
      stubClearDefaults(
        settings: buildSettings(
          smsRoute: const SmsSenderRoute(
            simSlot: 0,
            subscriptionId: 4,
            senderNumber: '+919820100001',
          ),
          whatsappRoute: const WhatsappSenderRoute(
            simSlot: 1,
            senderNumber: '+919820100002',
            cloudPhoneNumberId: 'phone_id_sim2',
            localAndroidPackage: 'com.whatsapp.w4b',
          ),
        ),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isTrue);
      expect(decision.smsRoute?.simSlot, equals(0));
      expect(decision.smsRoute?.subscriptionId, equals(4));
      expect(decision.smsRoute?.senderNumber, equals('+919820100001'));
      expect(decision.whatsappRoute?.simSlot, equals(1));
      expect(decision.whatsappRoute?.cloudPhoneNumberId, equals('phone_id_sim2'));
      expect(decision.whatsappRoute?.senderNumber, equals('+919820100002'));
      expect(decision.whatsappRoute?.localAndroidPackage, equals('com.whatsapp.w4b'));
    });

    test('skips SMS when daily cap reached while still dispatching WhatsApp', () async {
      stubClearDefaults(
        settings: buildSettings(dailySmsCap: 100, whatsappEnabled: true, smsEnabled: true),
        smsSentToday: 100,
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isTrue);
      expect(decision.status, DispatchStatus.partialSent);
      expect(decision.sendWhatsApp, isTrue);
      expect(decision.sendSms, isFalse);
      expect(decision.smsSkippedDueToCap, isTrue);
      expect(decision.smsRoute, isNull);
      expect(decision.whatsappRoute?.simSlot, equals(1));
    });

    test('returns SKIPPED_DAILY_LIMIT when cap reached and WhatsApp is OFF', () async {
      stubClearDefaults(
        settings: buildSettings(dailySmsCap: 100, whatsappEnabled: false, smsEnabled: true),
        smsSentToday: 105,
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedDailyLimit);
      expect(decision.smsSkippedDueToCap, isTrue);
    });

    test('returns SKIPPED_NO_CHANNEL when both channels are disabled', () async {
      stubClearDefaults(
        settings: buildSettings(whatsappEnabled: false, smsEnabled: false),
      );

      final decision = await engine.evaluate(
        const IncomingCallEvent(
          rawPhoneNumber: validCaller,
          direction: CallDirection.incoming,
          endedAtUtcMs: baseTimeMs,
        ),
      );

      expect(decision.shouldDispatch, isFalse);
      expect(decision.status, DispatchStatus.skippedNoChannel);
    });
  });
}
