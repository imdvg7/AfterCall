import pubspecRaw from '../../flutter_blueprint/pubspec.yaml?raw';
import firestoreRulesRaw from '../../flutter_blueprint/firestore.rules?raw';
import storageRulesRaw from '../../flutter_blueprint/storage.rules?raw';
import firestoreIndexesRaw from '../../flutter_blueprint/firestore.indexes.json?raw';
import firestoreSchemaRaw from '../../flutter_blueprint/FIRESTORE_SCHEMA.md?raw';
import projectStructureRaw from '../../flutter_blueprint/PROJECT_STRUCTURE.md?raw';
import tablesDartRaw from '../../flutter_blueprint/lib/core/database/tables.dart?raw';
import appDatabaseDartRaw from '../../flutter_blueprint/lib/core/database/app_database.dart?raw';
import dbConnectionDartRaw from '../../flutter_blueprint/lib/core/database/database_connection.dart?raw';
import analysisOptionsRaw from '../../flutter_blueprint/analysis_options.yaml?raw';
import phoneNormalizerRaw from '../../flutter_blueprint/lib/core/utils/phone_normalizer.dart?raw';
import dispatchModelsRaw from '../../flutter_blueprint/lib/features/dispatch/domain/dispatch_models.dart?raw';
import dispatchEngineRaw from '../../flutter_blueprint/lib/features/dispatch/domain/dispatch_decision_engine.dart?raw';
import dispatchTestRaw from '../../flutter_blueprint/test/dispatch_decision_engine_test.dart?raw';
import offlineReadmeRaw from '../../flutter_blueprint/OFFLINE_SETUP_README.md?raw';
import androidManifestRaw from '../../flutter_blueprint/android/app/src/main/AndroidManifest.xml?raw';
import filePathsXmlRaw from '../../flutter_blueprint/android/app/src/main/res/xml/file_paths.xml?raw';
import mainActivityKtRaw from '../../flutter_blueprint/android/app/src/main/kotlin/com/aftercall/mobile/MainActivity.kt?raw';
import callStateReceiverKtRaw from '../../flutter_blueprint/android/app/src/main/kotlin/com/aftercall/mobile/CallStateReceiver.kt?raw';
import postCallWorkerKtRaw from '../../flutter_blueprint/android/app/src/main/kotlin/com/aftercall/mobile/PostCallDispatchWorker.kt?raw';
import nativeSmsSenderKtRaw from '../../flutter_blueprint/android/app/src/main/kotlin/com/aftercall/mobile/NativeSmsSender.kt?raw';
import whatsappLocalSenderKtRaw from '../../flutter_blueprint/android/app/src/main/kotlin/com/aftercall/mobile/WhatsAppLocalSender.kt?raw';
import nativeCallChannelDartRaw from '../../flutter_blueprint/lib/features/dispatch/data/native_call_channel.dart?raw';
import permissionServiceDartRaw from '../../flutter_blueprint/lib/core/permissions/android_permission_service.dart?raw';
import driftDispatchRepoRaw from '../../flutter_blueprint/lib/features/dispatch/data/drift_dispatch_repository.dart?raw';
import offlineSyncServiceRaw from '../../flutter_blueprint/lib/features/dispatch/data/offline_sync_service.dart?raw';
import imageCompressorRaw from '../../flutter_blueprint/lib/features/assets/data/local_image_compressor.dart?raw';
import dialCodeHelperRaw from '../../flutter_blueprint/lib/features/settings/data/dial_code_helper.dart?raw';
import appProvidersRaw from '../../flutter_blueprint/lib/features/providers/app_providers.dart?raw';
import iosCallObserverRaw from '../../flutter_blueprint/ios/Runner/CallObserverBridge.swift?raw';
import appThemeRaw from '../../flutter_blueprint/lib/core/theme/app_theme.dart?raw';
import mainDartRaw from '../../flutter_blueprint/lib/main.dart?raw';
import appDartRaw from '../../flutter_blueprint/lib/app.dart?raw';
import homeScreenRaw from '../../flutter_blueprint/lib/features/home/presentation/home_screen.dart?raw';
import assetsScreenRaw from '../../flutter_blueprint/lib/features/assets/presentation/assets_screen.dart?raw';
import settingsScreenRaw from '../../flutter_blueprint/lib/features/settings/presentation/settings_screen.dart?raw';
import contactsScreenRaw from '../../flutter_blueprint/lib/features/contacts/presentation/contacts_screen.dart?raw';
import githubWorkflowRaw from '../../.github/workflows/build-apk.yml?raw';
import githubIosWorkflowRaw from '../../.github/workflows/build_ios.yml?raw';
import apkBuildRaw from '../../ApkBuild?raw';
import iosBuildRaw from '../../iOSBuild?raw';

export interface BlueprintFile {
  id: string;
  path: string;
  folder: string;
  name: string;
  language: 'yaml' | 'rules' | 'json' | 'dart' | 'markdown' | 'kotlin' | 'xml' | 'swift';
  summary: string;
  highlights: string[];
  content: string;
}

export const PHASE1_FILES: BlueprintFile[] = [
  {
    id: 'structure',
    path: 'PROJECT_STRUCTURE.md',
    folder: 'Root',
    name: 'PROJECT_STRUCTURE.md',
    language: 'markdown',
    summary: 'Clean feature-based Flutter layout separating core SQLite/security layers, 4 UI screens, Kotlin WorkManager plugin, Swift CallKit bridge, and Cloud Functions.',
    highlights: [
      'Riverpod state isolation per feature',
      'Zero circular dependencies between UI and dispatch core',
      'Dedicated android/, ios/, and functions/ folders mapped to Phases 3–4',
    ],
    content: projectStructureRaw,
  },
  {
    id: 'pubspec',
    path: 'pubspec.yaml',
    folder: 'Root',
    name: 'pubspec.yaml',
    language: 'yaml',
    summary: 'Production dependency manifest targeting Dart 3.5+ and Flutter 3.24+ using current stable Firebase, Drift 2.x, Riverpod 2.x, and E.164 parsing packages.',
    highlights: [
      'Zero deprecated or hallucinated packages',
      'flutter_image_compress enforces <= 500 KB card images',
      'phone_numbers_parser normalizes numbers to E.164 offline',
    ],
    content: pubspecRaw,
  },
  {
    id: 'analysis',
    path: 'analysis_options.yaml',
    folder: 'Root',
    name: 'analysis_options.yaml',
    language: 'yaml',
    summary: 'Strict Dart analyzer rules with strict casts, strict inference, and unawaited future detection for reliable background isolate execution.',
    highlights: [
      'Prevents silent unawaited async bugs in call dispatch',
      'Excludes generated *.g.dart Drift files from noise',
    ],
    content: analysisOptionsRaw,
  },
  {
    id: 'firestore-rules',
    path: 'firestore.rules',
    folder: 'Firebase',
    name: 'firestore.rules',
    language: 'rules',
    summary: 'Strict per-user Firestore isolation under /users/{uid}/... with runtime validation for E.164 IDs, repeatGapDays (0–365), dailySmsCap (1–1000), and <= 500 KB image metadata.',
    highlights: [
      'Default deny on all unmatched paths',
      'Immutable createdAt timestamp protection',
      'Append-only dispatch_history audit trail',
    ],
    content: firestoreRulesRaw,
  },
  {
    id: 'storage-rules',
    path: 'storage.rules',
    folder: 'Firebase',
    name: 'storage.rules',
    language: 'rules',
    summary: 'Firebase Storage security rules enforcing private per-user card image uploads with MIME allowlisting and a hard 512,000-byte cap.',
    highlights: [
      'Matches /users/{uid}/card_images/{fileName}',
      'Rejects non-image uploads and oversized files',
    ],
    content: storageRulesRaw,
  },
  {
    id: 'firestore-indexes',
    path: 'firestore.indexes.json',
    folder: 'Firebase',
    name: 'firestore.indexes.json',
    language: 'json',
    summary: 'Composite Firestore indexes supporting instant active-asset queries, status-filtered activity logs, and cooldown ledger sorting.',
    highlights: [
      'Covers assets (isActive, type, sortOrder)',
      'Covers dispatch_history (status, occurredAtMs DESC)',
    ],
    content: firestoreIndexesRaw,
  },
  {
    id: 'firestore-schema',
    path: 'FIRESTORE_SCHEMA.md',
    folder: 'Firebase',
    name: 'FIRESTORE_SCHEMA.md',
    language: 'markdown',
    summary: 'Complete document shapes for all 6 user-scoped Firestore collections and Storage path conventions mirroring local SQLite tables.',
    highlights: [
      'Explains offline-first local cache sync contract',
      'Documents iOS/VoIP server-side cooldown parity',
    ],
    content: firestoreSchemaRaw,
  },
  {
    id: 'drift-tables',
    path: 'lib/core/database/tables.dart',
    folder: 'lib/core/database',
    name: 'tables.dart',
    language: 'dart',
    summary: 'All 7 Drift SQLite tables including the exact contact_dispatch_log anti-spam schema, cached settings, assets, blocklist, history, daily SMS counter, and 30s debounce locks.',
    highlights: [
      'Exact contact_dispatch_log columns: phone_e164, last_sent_at, last_channels_sent, total_sent_count',
      'SQL CHECK constraints on repeatGapDays (0..365) and dailySmsCap (1..1000)',
      'Composite indexes for sub-millisecond background lookup',
    ],
    content: tablesDartRaw,
  },
  {
    id: 'drift-db',
    path: 'lib/core/database/app_database.dart',
    folder: 'lib/core/database',
    name: 'app_database.dart',
    language: 'dart',
    summary: 'Atomic Drift database class enabling WAL mode, transactional cooldown upserts, daily SMS cap increments, 30-second debounce locking, and full local wipe on logout.',
    highlights: [
      'WAL mode & busy_timeout = 5000 for concurrent isolate safety',
      'recordSuccessfulDispatch() updates count atomically',
      'acquireDebounceLock() eliminates duplicate PHONE_STATE callbacks',
    ],
    content: appDatabaseDartRaw,
  },
  {
    id: 'drift-conn',
    path: 'lib/core/database/database_connection.dart',
    folder: 'lib/core/database',
    name: 'database_connection.dart',
    language: 'dart',
    summary: 'Background-isolate SQLite connection using NativeDatabase.createInBackground so UI rendering never stalls during call-end triggers or sync operations.',
    highlights: [
      'Creates private app-sandboxed aftercall.sqlite file',
      'Enforces foreign_keys = ON and synchronous = NORMAL',
    ],
    content: dbConnectionDartRaw,
  },
  {
    id: 'phone-normalizer',
    path: 'lib/core/utils/phone_normalizer.dart',
    folder: 'Phase 2 · Domain & Tests',
    name: 'phone_normalizer.dart',
    language: 'dart',
    summary: 'Pure-Dart E.164 phone normalizer using phone_numbers_parser v9. Rejects unknown, private, withheld, alphabetic sender IDs, and shortcodes offline.',
    highlights: [
      'Enforces strict ^\\+[1-9][0-9]{6,14}$ format',
      'Rejects shortcodes (< 7 digits) like 112 or 56767',
      'Zero platform-channel dependency for fast unit tests',
    ],
    content: phoneNormalizerRaw,
  },
  {
    id: 'dispatch-models',
    path: 'lib/features/dispatch/domain/dispatch_models.dart',
    folder: 'Phase 2 · Domain & Tests',
    name: 'dispatch_models.dart',
    language: 'dart',
    summary: 'Immutable Dart 3 dispatch models featuring independent SmsSenderRoute (SIM slot, subscriptionId, sender number) and WhatsappSenderRoute (SIM/line slot, Cloud API phone_number_id, local package).',
    highlights: [
      'Independent SIM selection for SMS vs WhatsApp',
      'Clean DispatchStateRepository interface for isolated testing',
      'All 13 DispatchStatus audit codes aligned with firestore.rules',
    ],
    content: dispatchModelsRaw,
  },
  {
    id: 'dispatch-engine',
    path: 'lib/features/dispatch/domain/dispatch_decision_engine.dart',
    folder: 'Phase 2 · Domain & Tests',
    name: 'dispatch_decision_engine.dart',
    language: 'dart',
    summary: 'Complete 7-step anti-spam decision engine: Master switch, call triggers, E.164 validation, 30s debounce lock, blocklist/saved-contact guard, repeatGapDays cooldown ledger, and daily SMS cap.',
    highlights: [
      'Returns PARTIAL_SENT when SMS hits daily cap while WhatsApp still sends',
      'Attaches independent SmsSenderRoute and WhatsappSenderRoute per decision',
      'Pure UTC epoch ms math (86,400,000 ms/day) with zero DST drift',
    ],
    content: dispatchEngineRaw,
  },
  {
    id: 'dispatch-tests',
    path: 'test/dispatch_decision_engine_test.dart',
    folder: 'Phase 2 · Domain & Tests',
    name: 'dispatch_decision_engine_test.dart',
    language: 'dart',
    summary: '17 unit tests using flutter_test and mocktail verifying E.164 parsing, debounce lock, blocklist, exact cooldown boundaries, sendOnceEver, daily SMS cap, and independent SIM routing.',
    highlights: [
      'Tests exact repeatGapDays boundary (4.99d skipped, 5.0d sent)',
      'Tests repeatGapDays = 0 immediate repeat delivery',
      'Verifies SMS on SIM 1 + WhatsApp Business on SIM 2 independently',
    ],
    content: dispatchTestRaw,
  },
  {
    id: 'offline-readme',
    path: 'OFFLINE_SETUP_README.md',
    folder: 'Phase 3 · Offline Android Native',
    name: 'OFFLINE_SETUP_README.md',
    language: 'markdown',
    summary: 'Step-by-step Git export & offline APK build guide requiring zero Firebase projects, zero API keys, and zero external servers.',
    highlights: [
      'flutter build apk --release installs directly on your phone',
      'Zero google-services.json required',
      'Gradle snippets for WorkManager 2.9.1 & core-ktx',
    ],
    content: offlineReadmeRaw,
  },
  {
    id: 'android-manifest',
    path: 'android/app/src/main/AndroidManifest.xml',
    folder: 'Phase 3 · Offline Android Native',
    name: 'AndroidManifest.xml',
    language: 'xml',
    summary: 'Complete API 26–35 manifest with telephony, SMS, Contacts, Android 13+ notification permissions, package visibility <queries> for WhatsApp/WA Business, CallStateReceiver, and FileProvider.',
    highlights: [
      'allowBackup=false prevents leaking local dispatch history',
      'Declares <queries> for com.whatsapp and com.whatsapp.w4b',
      'Registers event-driven CallStateReceiver & FileProvider',
    ],
    content: androidManifestRaw,
  },
  {
    id: 'file-paths',
    path: 'android/app/src/main/res/xml/file_paths.xml',
    folder: 'Phase 3 · Offline Android Native',
    name: 'file_paths.xml',
    language: 'xml',
    summary: 'Secure FileProvider path definitions granting WhatsApp temporary read access to locally compressed contact card images.',
    highlights: [
      'Scoped strictly to aftercall_assets/ and aftercall_share/',
      'Android 7+ FileUriExposedException safe',
    ],
    content: filePathsXmlRaw,
  },
  {
    id: 'main-activity-kt',
    path: 'android/app/src/main/kotlin/com/aftercall/mobile/MainActivity.kt',
    folder: 'Phase 3 · Offline Android Native',
    name: 'MainActivity.kt',
    language: 'kotlin',
    summary: 'Flutter MethodChannel bridge providing live dual-SIM discovery (getActiveSims), direct SMS sending, local WhatsApp launching, and offline config mirroring for background execution.',
    highlights: [
      'Returns simSlot, subscriptionId, carrierName, and phoneNumber',
      'Mirrors Drift settings into private SharedPreferences',
      'Consumes background dispatch events cleanly on app launch',
    ],
    content: mainActivityKtRaw,
  },
  {
    id: 'call-receiver-kt',
    path: 'android/app/src/main/kotlin/com/aftercall/mobile/CallStateReceiver.kt',
    folder: 'Phase 3 · Offline Android Native',
    name: 'CallStateReceiver.kt',
    language: 'kotlin',
    summary: 'Strictly event-driven BroadcastReceiver listening to PHONE_STATE transitions with persistent FSM state and instant WorkManager OneTimeWorkRequest handoff.',
    highlights: [
      'Zero polling timers, zero wake locks, zero background threads',
      'Survives OS process death between RINGING and IDLE',
      'Distinguishes incoming, outgoing, and missed calls',
    ],
    content: callStateReceiverKtRaw,
  },
  {
    id: 'post-call-worker-kt',
    path: 'android/app/src/main/kotlin/com/aftercall/mobile/PostCallDispatchWorker.kt',
    folder: 'Phase 3 · Offline Android Native',
    name: 'PostCallDispatchWorker.kt',
    language: 'kotlin',
    summary: '100% offline WorkManager Worker executing anti-spam cooldown checks, blocklist, saved contacts check, daily SMS cap, dual-SIM SMS, and local WhatsApp dispatch—even when the Flutter UI is closed.',
    highlights: [
      'Reads offline JSON snapshot with zero internet dependency',
      'Updates cooldown ledger & daily SMS counter atomically',
      'Appends bounded audit trail (last 200 events) for Home UI',
    ],
    content: postCallWorkerKtRaw,
  },
  {
    id: 'native-sms-kt',
    path: 'android/app/src/main/kotlin/com/aftercall/mobile/NativeSmsSender.kt',
    folder: 'Phase 3 · Offline Android Native',
    name: 'NativeSmsSender.kt',
    language: 'kotlin',
    summary: 'Dual-SIM SmsManager wrapper compatible with Android API 26–35 using modern createForSubscriptionId on API 31+ and multipart message splitting.',
    highlights: [
      'Respects independently chosen SMS SIM slot or subscriptionId',
      'Handles long contact cards via divideMessage + sendMultipartTextMessage',
    ],
    content: nativeSmsSenderKtRaw,
  },
  {
    id: 'whatsapp-local-kt',
    path: 'android/app/src/main/kotlin/com/aftercall/mobile/WhatsAppLocalSender.kt',
    folder: 'Phase 3 · Offline Android Native',
    name: 'WhatsAppLocalSender.kt',
    language: 'kotlin',
    summary: 'Local on-device WhatsApp / WhatsApp Business launcher using FileProvider URIs for compressed card images and high-priority Android 13+ notification alerts for locked/Doze states.',
    highlights: [
      'Independently targets com.whatsapp or com.whatsapp.w4b',
      'Attaches local compressed JPG/PNG via content:// URI',
      'No Accessibility hacks or external Cloud API servers',
    ],
    content: whatsappLocalSenderKtRaw,
  },
  {
    id: 'native-channel-dart',
    path: 'lib/features/dispatch/data/native_call_channel.dart',
    folder: 'Phase 3 · Offline Android Native',
    name: 'native_call_channel.dart',
    language: 'dart',
    summary: 'Typed Dart 3 MethodChannel client bridging Drift SQLite settings, active assets, and blocklist to Android’s native dual-SIM and WorkManager engine.',
    highlights: [
      'DeviceSimInfo model powers independent SIM dropdowns in Settings',
      'syncOfflineConfig() keeps background worker in sync with Drift',
    ],
    content: nativeCallChannelDartRaw,
  },
  {
    id: 'android-permissions-dart',
    path: 'lib/core/permissions/android_permission_service.dart',
    folder: 'Phase 3 · Offline Android Native',
    name: 'android_permission_service.dart',
    language: 'dart',
    summary: 'Android 13–15 runtime permission service bundling pre-permission rationale copy for Phone State, SMS, Contacts, and Notifications.',
    highlights: [
      'Explains call-log & SMS usage before system prompts',
      'Graceful openAppSettings() fallback if permanently denied',
    ],
    content: permissionServiceDartRaw,
  },
  {
    id: 'drift-dispatch-repo',
    path: 'lib/features/dispatch/data/drift_dispatch_repository.dart',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'drift_dispatch_repository.dart',
    language: 'dart',
    summary: 'Concrete offline DispatchStateRepository reading settings, independent SMS/WhatsApp SIM routes, blocklist, cooldown ledger, and daily SMS count directly from Drift SQLite.',
    highlights: [
      'Seeds safe default local settings on first launch (ensureDefaultSettings)',
      'Zero Firebase or internet calls required',
    ],
    content: driftDispatchRepoRaw,
  },
  {
    id: 'offline-sync-service',
    path: 'lib/features/dispatch/data/offline_sync_service.dart',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'offline_sync_service.dart',
    language: 'dart',
    summary: 'Bidirectional on-phone sync service mirroring Drift settings, active text/links/image paths, and blocklist to Android’s background worker and pulling dispatch audit rows back into SQLite.',
    highlights: [
      'Keeps PostCallDispatchWorker working even when UI is closed',
      'Imports SENT/PARTIAL_SENT rows and increments cooldown atomically',
      'Supports full local log reset',
    ],
    content: offlineSyncServiceRaw,
  },
  {
    id: 'image-compressor',
    path: 'lib/features/assets/data/local_image_compressor.dart',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'local_image_compressor.dart',
    language: 'dart',
    summary: 'Gallery picker + iterative JPEG compressor guaranteeing contact card images stay strictly <= 500 KB inside FileProvider-accessible aftercall_assets/ storage.',
    highlights: [
      'Steps down quality cleanly from 85 to 25 until <= 512,000 bytes',
      'Saves directly into Android FileProvider-shared local path',
    ],
    content: imageCompressorRaw,
  },
  {
    id: 'dial-code-helper',
    path: 'lib/features/settings/data/dial_code_helper.dart',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'dial_code_helper.dart',
    language: 'dart',
    summary: 'Lightweight ISO-3166-1 to dial-code lookup consumed by OfflineSyncService for Android background E.164 normalization.',
    highlights: [
      'Zero external package overhead',
      'Covers IN, US, GB, AU, AE, SG, DE, FR, and South Asia',
    ],
    content: dialCodeHelperRaw,
  },
  {
    id: 'app-providers',
    path: 'lib/features/providers/app_providers.dart',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'app_providers.dart',
    language: 'dart',
    summary: 'Riverpod 2.x dependency graph wiring AppDatabase, OfflineSyncService, live dual-SIM discovery (activeSimsProvider), image compressor, and reactive Drift streams.',
    highlights: [
      'Clean singletons ready for Phase 5’s 4-screen UI',
      'Disposes SQLite cleanly on ProviderScope teardown',
    ],
    content: appProvidersRaw,
  },
  {
    id: 'ios-call-observer',
    path: 'ios/Runner/CallObserverBridge.swift',
    folder: 'Phase 4 · Offline Sync & iOS',
    name: 'CallObserverBridge.swift',
    language: 'swift',
    summary: 'App-Store compliant iOS 16+ CallKit observer respecting Apple’s sandbox—fires a local interactive notification when a call disconnects for one-tap follow-up.',
    highlights: [
      'Zero private APIs or fake background caller scraping',
      '100% offline local UNUserNotificationCenter alerts',
    ],
    content: iosCallObserverRaw,
  },
  {
    id: 'app-theme-dart',
    path: 'lib/core/theme/app_theme.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'app_theme.dart',
    language: 'dart',
    summary: 'Clean Material 3 light theme using Flutter 3.24+ ColorScheme.fromSeed matching the warm ivory and coral-accent editorial palette.',
    highlights: [
      'Zero deprecated ThemeData or withValues() incompatibilities',
      'Consistent 16 px hairline-bordered cards & NavigationBar styling',
    ],
    content: appThemeRaw,
  },
  {
    id: 'main-dart',
    path: 'lib/main.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'main.dart',
    language: 'dart',
    summary: 'App entry point bootstrapping offline Drift SQLite defaults, draining pending Android background call events, and syncing config before first frame.',
    highlights: [
      '100% local boot — zero Firebase.initializeApp() required',
      'UncontrolledProviderScope ensures ready DB on frame 1',
    ],
    content: mainDartRaw,
  },
  {
    id: 'app-dart',
    path: 'lib/app.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'app.dart',
    language: 'dart',
    summary: '4-tab Material 3 NavigationBar shell with WidgetsBindingObserver lifecycle sync pulling background call events whenever the user returns to the app.',
    highlights: [
      'IndexedStack preserves scroll & state across all 4 screens',
      'Automatically refreshes daily SMS count on app resume',
    ],
    content: appDartRaw,
  },
  {
    id: 'home-screen',
    path: 'lib/features/home/presentation/home_screen.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'home_screen.dart',
    language: 'dart',
    summary: 'Screen 1 (Home): One-tap Master Automation kill switch, Android permission rationale banner, Sent/Cooldown/SMS Left stat cards, and pull-to-refresh activity log.',
    highlights: [
      'Shows active gap interval, SMS SIM, and WhatsApp line summary',
      'Live Drift stream updates immediately after call events',
    ],
    content: homeScreenRaw,
  },
  {
    id: 'assets-screen',
    path: 'lib/features/assets/presentation/assets_screen.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'assets_screen.dart',
    language: 'dart',
    summary: 'Screen 2 (Assets): Grouped Text Cards, compressed Card Images (<= 500 KB), and HTTPS Business Links with + Add sheet, Active switches, and safe deletion.',
    highlights: [
      'Disposes TextEditingControllers cleanly after dialogs',
      'Immediately syncs active asset changes to Android worker',
    ],
    content: assetsScreenRaw,
  },
  {
    id: 'settings-screen',
    path: 'lib/features/settings/presentation/settings_screen.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'settings_screen.dart',
    language: 'dart',
    summary: 'Screen 3 (Rules & Settings): Single-day repeatGapDays slider (0–365), Send Only Once Ever, call triggers, daily SMS cap, and independent live dual-SIM selectors for Auto SMS and Auto WhatsApp.',
    highlights: [
      'Guards dropdown values if a SIM card is removed',
      'Independent WhatsApp vs WA Business package toggle',
    ],
    content: settingsScreenRaw,
  },
  {
    id: 'contacts-screen',
    path: 'lib/features/contacts/presentation/contacts_screen.dart',
    folder: 'Phase 5 · Flutter UI (4 Screens)',
    name: 'contacts_screen.dart',
    language: 'dart',
    summary: 'Screen 4 (Contacts & Privacy): Skip Saved Contacts toggle, E.164 blocklist with manual entry + phonebook picker import, offline privacy notice, and log reset.',
    highlights: [
      'Normalizes entered & imported numbers via PhoneNormalizer',
      'Resets both Drift tables and Android native cooldown mirror',
    ],
    content: contactsScreenRaw,
  },
  {
    id: 'github-actions-apk',
    path: '.github/workflows/build-apk.yml',
    folder: 'CI · GitHub Actions',
    name: 'build-apk.yml',
    language: 'yaml',
    summary: 'Ready-to-run GitHub Actions workflow that creates the Android Flutter scaffold, injects WorkManager & minSdk 26/targetSdk 35, runs build_runner & unit tests, and uploads AfterCall-offline.apk.',
    highlights: [
      'Works from Fedora with zero local Android SDK install',
      'Supports manual one-click Run workflow (workflow_dispatch)',
      'Uploads downloadable APK artifact retained for 30 days',
    ],
    content: githubWorkflowRaw,
  },
  {
    id: 'github-actions-ios',
    path: '.github/workflows/build_ios.yml',
    folder: 'CI · GitHub Actions',
    name: 'build_ios.yml',
    language: 'yaml',
    summary: 'GitHub Actions macOS workflow named build_ios that configures iOS 16.0 & Info.plist privacy strings, type-checks CallObserverBridge.swift, runs tests, and packages an unsigned .ipa artifact.',
    highlights: [
      'Builds cleanly on macos-latest without Apple Developer certs in CI',
      'Type-checks CallObserverBridge.swift with xcrun swiftc',
      'Ready to sign/sideload via AltStore, Sideloadly, or Xcode',
    ],
    content: githubIosWorkflowRaw,
  },
  {
    id: 'local-apk-build',
    path: 'ApkBuild',
    folder: 'Local Build Scripts',
    name: 'ApkBuild',
    language: 'markdown',
    summary: 'Executable Fedora 44 x86_64 bash script that installs Java 17, Flutter 3.27.4, and Android SDK 35 if missing, patches Gradle, runs tests, and outputs artifacts/AfterCall-offline.apk.',
    highlights: [
      'Tailored for Fedora Linux 44 (dnf + x86_64)',
      'Runs build_runner, flutter test, and release APK build',
    ],
    content: apkBuildRaw,
  },
  {
    id: 'local-ios-build',
    path: 'iOSBuild',
    folder: 'Local Build Scripts',
    name: 'iOSBuild',
    language: 'markdown',
    summary: 'Executable iOS build script for macOS + Xcode producing artifacts/AfterCall-offline-unsigned.ipa (and explains clearly why Linux cannot compile iOS binaries natively).',
    highlights: [
      'Configures iOS 16.0 & Info.plist privacy strings automatically',
      'Type-checks CallObserverBridge.swift before building',
    ],
    content: iosBuildRaw,
  },
];

export interface SqlTableMeta {
  name: string;
  purpose: string;
  indexes: string[];
  columns: {
    name: string;
    type: string;
    key?: string;
    note: string;
  }[];
}

export const DRIFT_TABLES_META: SqlTableMeta[] = [
  {
    name: 'contact_dispatch_log',
    purpose: 'Core anti-spam cooldown ledger queried on every qualifying call end.',
    indexes: ['PRIMARY KEY (phone_e164)', 'idx_contact_dispatch_last_sent (last_sent_at)'],
    columns: [
      { name: 'phone_e164', type: 'TEXT', key: 'PK', note: 'Normalized E.164 number (e.g. +919876543210)' },
      { name: 'last_sent_at', type: 'INTEGER', note: 'UTC epoch milliseconds of last successful dispatch' },
      { name: 'last_channels_sent', type: 'TEXT', note: 'Comma-separated channels (whatsapp,sms)' },
      { name: 'total_sent_count', type: 'INTEGER', note: 'Cumulative sends (default 1)' },
    ],
  },
  {
    name: 'automation_settings_cache',
    purpose: 'Singleton offline cache read with zero network delay inside background triggers.',
    indexes: ['PRIMARY KEY (id = 1)'],
    columns: [
      { name: 'id', type: 'INTEGER', key: 'PK', note: 'Always 1 for single-user active session' },
      { name: 'master_enabled', type: 'INTEGER', note: 'Global ON/OFF kill switch' },
      { name: 'trigger_incoming / outgoing / missed', type: 'INTEGER', note: 'Boolean flags per call direction' },
      { name: 'repeat_gap_days', type: 'INTEGER', note: 'CHECK (0..365), default 5 days' },
      { name: 'send_once_ever', type: 'INTEGER', note: 'When true, sends strictly once per E.164' },
      { name: 'daily_sms_cap', type: 'INTEGER', note: 'CHECK (1..1000), default 100 SMS/day' },
      { name: 'sms_sim_slot / sms_sender_number', type: 'INT / TEXT NULL', note: 'Independent SMS SIM (-1 default, 0 SIM 1, 1 SIM 2)' },
      { name: 'whatsapp_sim_slot / whatsapp_sender_number', type: 'INT / TEXT NULL', note: 'Independent WhatsApp SIM / Business Line selection' },
      { name: 'whatsapp_phone_number_id', type: 'TEXT NULL', note: 'Cloud API sender ID bound to selected WhatsApp line' },
      { name: 'whatsapp_local_package', type: 'TEXT', note: 'com.whatsapp | com.whatsapp.w4b (fallback)' },
    ],
  },
  {
    name: 'message_assets',
    purpose: 'Locally cached Text Cards, Card Images (<= 500 KB), and Business Links.',
    indexes: ['PRIMARY KEY (id)', 'idx_assets_active_type (is_active, type, sort_order)'],
    columns: [
      { name: 'id', type: 'TEXT', key: 'PK', note: 'UUID mirrored from Firestore' },
      { name: 'type', type: 'TEXT', note: 'text_card | card_image | business_link' },
      { name: 'title', type: 'TEXT', note: '1–80 char label shown in Assets screen' },
      { name: 'text_body / url', type: 'TEXT NULL', note: 'Payload for text card or HTTPS link' },
      { name: 'local_file_path / file_size_bytes', type: 'TEXT / INT', note: 'Cached compressed image (<= 512,000 B)' },
      { name: 'is_active', type: 'INTEGER', note: 'Included in automatic post-call delivery' },
    ],
  },
  {
    name: 'blocklist_entries',
    purpose: 'Excluded phone numbers blocked from automated SMS or WhatsApp replies.',
    indexes: ['PRIMARY KEY (phone_e164)'],
    columns: [
      { name: 'phone_e164', type: 'TEXT', key: 'PK', note: 'Normalized E.164 number' },
      { name: 'label', type: 'TEXT NULL', note: 'Optional contact name or note' },
      { name: 'source', type: 'TEXT', note: 'manual | contacts' },
      { name: 'added_at_ms', type: 'INTEGER', note: 'UTC epoch milliseconds' },
    ],
  },
  {
    name: 'daily_sms_counter',
    purpose: 'Atomic daily safety counter preventing carrier spam caps or bill shocks.',
    indexes: ['PRIMARY KEY (date_key)'],
    columns: [
      { name: 'date_key', type: 'TEXT(10)', key: 'PK', note: 'Calendar date key (YYYY-MM-DD)' },
      { name: 'sent_count', type: 'INTEGER', note: 'SMS messages sent today' },
      { name: 'updated_at_ms', type: 'INTEGER', note: 'UTC epoch milliseconds' },
    ],
  },
  {
    name: 'debounce_locks',
    purpose: 'Prevents duplicate dispatches from repeated OS PHONE_STATE IDLE callbacks.',
    indexes: ['PRIMARY KEY (phone_e164)'],
    columns: [
      { name: 'phone_e164', type: 'TEXT', key: 'PK', note: 'Target caller number' },
      { name: 'last_event_at_ms', type: 'INTEGER', note: 'Window defaults to 30,000 ms' },
      { name: 'call_signature', type: 'TEXT', note: 'Direction + rounded timestamp hash' },
    ],
  },
  {
    name: 'dispatch_history_log',
    purpose: 'Append-only audit trail powering Home screen stats and Recent Activity list.',
    indexes: ['PRIMARY KEY (id)', 'idx_history_status_time (status, occurred_at_ms)'],
    columns: [
      { name: 'id', type: 'TEXT', key: 'PK', note: 'UUID event identifier' },
      { name: 'phone_e164', type: 'TEXT', note: 'Caller E.164 (or UNKNOWN)' },
      { name: 'call_direction', type: 'TEXT', note: 'incoming | outgoing | missed' },
      { name: 'status', type: 'TEXT', note: 'SENT | PARTIAL_SENT | SKIPPED_* | FAILED' },
      { name: 'detail_message', type: 'TEXT NULL', note: 'Human-readable skip/error explanation' },
    ],
  },
];

export const ROADMAP_PHASES = [
  {
    phase: 'Phase 1',
    title: 'Architecture, Rules & Data Schema',
    status: 'Completed' as const,
    detail: 'Folder structure, pubspec.yaml, Firestore & Storage rules, composite indexes, and local Drift SQLite database (7 tables).',
  },
  {
    phase: 'Phase 2',
    title: 'DispatchDecisionEngine & Unit Tests',
    status: 'Completed' as const,
    detail: 'E.164 normalization, Repeat Gap Days cooldown check, blocklist, daily SMS cap, 30s debounce, independent SMS/WhatsApp SIM routing, and 17 unit tests.',
  },
  {
    phase: 'Phase 3',
    title: 'Offline Android Kotlin Bridge',
    status: 'Completed' as const,
    detail: '100% on-phone BroadcastReceiver, WorkManager Worker, dual-SIM SmsManager, local WhatsApp/WA Business sender, Manifest, and permissions (no server).',
  },
  {
    phase: 'Phase 4',
    title: 'Offline Drift Sync & iOS Bridge',
    status: 'Completed' as const,
    detail: 'Local Drift repositories, <= 500 KB image compressor, Riverpod providers, bidirectional Android offline sync, and compliant iOS CallKit bridge.',
  },
  {
    phase: 'Phase 5',
    title: '4-Screen Material 3 Flutter UI',
    status: 'Completed' as const,
    detail: 'Complete main.dart, Home, Assets, Rules & Settings (with independent live dual-SIM selectors), and Contacts & Privacy—ready to build offline APK.',
  },
];
