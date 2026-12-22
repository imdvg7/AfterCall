import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/permissions/android_permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hasPermissions = true;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    if (!Platform.isAndroid) return;
    try {
      final ok = await ref.read(permissionServiceProvider).hasCorePermissions();
      if (mounted) {
        setState(() => _hasPermissions = ok);
      }
    } catch (err) {
      debugPrint('AfterCall permission check skipped: $err');
    }
  }

  Future<void> _toggleMaster(AutomationSettingsCacheData current) async {
    final db = ref.read(appDatabaseProvider);
    final nextValue = !current.masterEnabled;
    await db.upsertSettings(
      AutomationSettingsCacheCompanion(
        id: const Value(1),
        userId: Value(current.userId),
        masterEnabled: Value(nextValue),
        triggerIncoming: Value(current.triggerIncoming),
        triggerOutgoing: Value(current.triggerOutgoing),
        triggerMissed: Value(current.triggerMissed),
        whatsappEnabled: Value(current.whatsappEnabled),
        smsEnabled: Value(current.smsEnabled),
        useAndroidLocalWhatsappFallback: Value(current.useAndroidLocalWhatsappFallback),
        smsSimSlot: Value(current.smsSimSlot),
        smsSimSubscriptionId: Value(current.smsSimSubscriptionId),
        smsSenderNumber: Value(current.smsSenderNumber),
        whatsappSimSlot: Value(current.whatsappSimSlot),
        whatsappSenderNumber: Value(current.whatsappSenderNumber),
        whatsappPhoneNumberId: Value(current.whatsappPhoneNumberId),
        whatsappLocalPackage: Value(current.whatsappLocalPackage),
        repeatGapDays: Value(current.repeatGapDays),
        sendOnceEver: Value(current.sendOnceEver),
        dailySmsCap: Value(current.dailySmsCap),
        skipSavedContacts: Value(current.skipSavedContacts),
        defaultCountryIso: Value(current.defaultCountryIso),
        updatedAtMs: Value(DateTime.now().toUtc().millisecondsSinceEpoch),
      ),
    );
    await ref.read(offlineSyncServiceProvider).pushConfigToNative();
  }

  Future<void> _showPermissionRationaleDialog() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('On-Phone Permissions Needed'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: AndroidPermissionService.requiredRationales
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.explanation,
                            style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Not Now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (proceed != true) return;
    await ref.read(permissionServiceProvider).requestAll();
    await _checkPermissions();
    ref.invalidate(activeSimsProvider);
  }

  Future<void> _refresh() async {
    await ref.read(offlineSyncServiceProvider).pullPendingEventsFromNative();
    ref.invalidate(dailySmsCountProvider);
    ref.invalidate(activeSimsProvider);
    await _checkPermissions();
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsStreamProvider);
    final historyAsync = ref.watch(recentHistoryProvider);
    final smsCountAsync = ref.watch(dailySmsCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AfterCall'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                'Offline · Local',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (Platform.isAndroid && !_hasPermissions) ...[
              Card(
                color: const Color(0xFFFFF4ED),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.security_outlined, color: AppTheme.accent),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Grant Phone & SMS permissions so post-call automation runs locally.',
                          style: TextStyle(fontSize: 13, color: AppTheme.ink),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _showPermissionRationaleDialog,
                        child: const Text('Grant'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            settingsAsync.when(
              loading: () => const _LoadingCard(height: 96),
              error: (Object err, StackTrace _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading settings: $err'),
                ),
              ),
              data: (AutomationSettingsCacheData? settings) {
                if (settings == null) {
                  return const _LoadingCard(height: 96);
                }
                final isOn = settings.masterEnabled;
                return InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _toggleMaster(settings),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isOn ? AppTheme.ink : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isOn ? AppTheme.ink : const Color(0xFFD8DEE6),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Master Automation',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isOn ? Colors.white70 : AppTheme.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isOn ? 'Active' : 'Paused',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: isOn ? Colors.white : AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Gap ${settings.sendOnceEver ? "Once Ever" : "${settings.repeatGapDays}d"} · SMS SIM ${settings.smsSimSlot < 0 ? "Default" : settings.smsSimSlot + 1} · WA ${settings.whatsappLocalPackage == "com.whatsapp.w4b" ? "Business" : "Personal"}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isOn ? Colors.white70 : AppTheme.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isOn ? AppTheme.accent : const Color(0xFFF1F5F9),
                          ),
                          child: Icon(
                            Icons.power_settings_new,
                            size: 28,
                            color: isOn ? Colors.white : AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Builder(
              builder: (BuildContext context) {
                final cap = settingsAsync.valueOrNull?.dailySmsCap ?? 100;
                final smsSent = smsCountAsync.valueOrNull ?? 0;
                final events = historyAsync.valueOrNull ?? const <DispatchHistoryLogData>[];
                final nowDay = DateFormat('yyyy-MM-dd').format(DateTime.now());
                final sentToday = events.where((e) {
                  final d = DateFormat('yyyy-MM-dd').format(
                    DateTime.fromMillisecondsSinceEpoch(e.occurredAtMs),
                  );
                  return d == nowDay && (e.status == 'SENT' || e.status == 'PARTIAL_SENT');
                }).length;
                final skippedCooldown = events.where((e) => e.status == 'SKIPPED_COOLDOWN').length;
                final remaining = (cap - smsSent).clamp(0, cap);

                return Row(
                  children: [
                    Expanded(
                      child: _StatCard(label: 'Sent Today', value: '$sentToday'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(label: 'Cooldown Skips', value: '$skippedCooldown'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(label: 'SMS Left', value: '$remaining'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            const Text(
              'Recent Activity',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 10),
            historyAsync.when(
              loading: () => const _LoadingCard(height: 140),
              error: (Object err, StackTrace _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading activity: $err'),
                ),
              ),
              data: (List<DispatchHistoryLogData> items) {
                if (items.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'No post-call events recorded yet. Turn Master Automation ON to start.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppTheme.inkMuted, fontSize: 13),
                        ),
                      ),
                    ),
                  );
                }

                return Card(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (BuildContext context, int index) {
                      final row = items[index];
                      final isSent = row.status == 'SENT' || row.status == 'PARTIAL_SENT';
                      final timeStr = DateFormat('dd MMM, hh:mm a').format(
                        DateTime.fromMillisecondsSinceEpoch(row.occurredAtMs),
                      );

                      return ListTile(
                        title: Text(
                          row.phoneE164,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        subtitle: Text(
                          '$timeStr · ${row.callDirection.toUpperCase()} · ${row.detailMessage ?? row.status}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                        ),
                        trailing: Text(
                          isSent ? 'SENT' : 'SKIP',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isSent ? const Color(0xFF15803D) : const Color(0xFFD97706),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SizedBox(
        height: height,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
  }
}
