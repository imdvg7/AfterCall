import { useMemo, useState } from 'react';
import { CheckCircle2, ShieldAlert, PauseCircle, Ban, Clock } from 'lucide-react';
import { DRIFT_TABLES_META } from '../data/phase1Data';

type TabKey = 'sqlite' | 'firestore' | 'simulator';

const FIRESTORE_COLLECTIONS = [
  {
    path: '/users/{uid}',
    mode: 'Owner read/write',
    desc: 'User profile metadata (email, displayName, immutable createdAt).',
  },
  {
    path: '/users/{uid}/settings/automation',
    mode: 'Owner read/write',
    desc: 'Single document enforcing repeatGapDays (0..365), dailySmsCap (1..1000), and trigger switches.',
  },
  {
    path: '/users/{uid}/assets/{assetId}',
    mode: 'Owner read/write',
    desc: 'Active/inactive Text Contact Cards, Card Images (<= 512,000 bytes), and HTTPS Business Links.',
  },
  {
    path: '/users/{uid}/blocklist/{phoneE164}',
    mode: 'Owner read/write',
    desc: 'Keyed by normalized E.164 regex (^\\+[1-9][0-9]{6,14}$) for O(1) lookups.',
  },
  {
    path: '/users/{uid}/contact_dispatch_log/{phoneE164}',
    mode: 'Owner + Cloud Function',
    desc: 'Cloud-mirrored anti-spam cooldown ledger shared across Android, iOS, and VoIP webhooks.',
  },
  {
    path: '/users/{uid}/dispatch_history/{eventId}',
    mode: 'Append-only audit',
    desc: 'Immutable event log (allow update: if false) tracking SENT and SKIPPED_* outcomes.',
  },
  {
    path: 'Storage: /users/{uid}/card_images/{fileName}',
    mode: 'MIME + <= 500 KB',
    desc: 'Accepts only image/jpeg, image/png, or image/webp strictly <= 512,000 bytes.',
  },
];

export function SchemaWorkbench() {
  const [activeTab, setActiveTab] = useState<TabKey>('sqlite');

  // Cooldown decision simulator state
  const [masterOn, setMasterOn] = useState(true);
  const [phoneInput, setPhoneInput] = useState('+919876543210');
  const [callDirection, setCallDirection] = useState<'incoming' | 'outgoing' | 'missed'>('incoming');
  const [triggerIncoming, setTriggerIncoming] = useState(true);
  const [triggerOutgoing, setTriggerOutgoing] = useState(false);
  const [triggerMissed, setTriggerMissed] = useState(true);
  const [isBlocked, setIsBlocked] = useState(false);
  const [isSavedContact, setIsSavedContact] = useState(false);
  const [skipSaved, setSkipSaved] = useState(false);
  const [hasPriorRecord, setHasPriorRecord] = useState(true);
  const [daysAgo, setDaysAgo] = useState(3);
  const [repeatGapDays, setRepeatGapDays] = useState(5);
  const [sendOnceEver, setSendOnceEver] = useState(false);
  const [smsSentToday, setSmsSentToday] = useState(42);
  const [dailySmsCap, setDailySmsCap] = useState(100);
  const [duplicateCallback, setDuplicateCallback] = useState(false);
  const [smsSimSlot, setSmsSimSlot] = useState<'default' | 'sim1' | 'sim2'>('sim1');
  const [waSimSlot, setWaSimSlot] = useState<'default' | 'sim1' | 'sim2'>('sim2');

  const formatSim = (slot: 'default' | 'sim1' | 'sim2', kind: 'sms' | 'wa') => {
    if (slot === 'default') return kind === 'sms' ? 'Default SIM' : 'Default WA Line';
    if (slot === 'sim1') return kind === 'sms' ? 'SIM 1 (+91 98201 00001)' : 'SIM 1 (+91 98201 00001)';
    return kind === 'sms' ? 'SIM 2 (+91 98201 00002)' : 'SIM 2 (+91 98201 00002)';
  };

  const decision = useMemo(() => {
    if (!masterOn) {
      return {
        status: 'SKIPPED_MASTER_OFF',
        allow: false,
        title: 'Aborted — Master Automation is OFF',
        reason: 'Global pause switch in automation_settings_cache is disabled.',
        icon: PauseCircle,
        tone: 'text-[#5A6270]',
        bg: 'bg-[#F3F4F6]',
      };
    }

    const triggerAllowed =
      (callDirection === 'incoming' && triggerIncoming) ||
      (callDirection === 'outgoing' && triggerOutgoing) ||
      (callDirection === 'missed' && triggerMissed);
    if (!triggerAllowed) {
      return {
        status: 'SKIPPED_TRIGGER_DISABLED',
        allow: false,
        title: 'Aborted — Call direction disabled',
        reason: `Automation is turned off for ${callDirection} calls.`,
        icon: PauseCircle,
        tone: 'text-[#5A6270]',
        bg: 'bg-[#F3F4F6]',
      };
    }

    const normalized = phoneInput.replace(/[\s()-]/g, '');
    if (!/^\+[1-9][0-9]{6,14}$/.test(normalized)) {
      return {
        status: 'SKIPPED_INVALID_NUMBER',
        allow: false,
        title: 'Aborted — Unknown or non-E.164 number',
        reason: 'Shortcodes, private callers, and invalid formats are skipped safely.',
        icon: ShieldAlert,
        tone: 'text-[#D97706]',
        bg: 'bg-[#FEF3C7]',
      };
    }

    if (duplicateCallback) {
      return {
        status: 'SKIPPED_DEBOUNCE',
        allow: false,
        title: 'Ignored — Duplicate callback within 30s',
        reason: 'debounce_locks rejected a repeated OS PHONE_STATE IDLE event.',
        icon: Clock,
        tone: 'text-[#D97706]',
        bg: 'bg-[#FEF3C7]',
      };
    }

    if (isBlocked) {
      return {
        status: 'SKIPPED_BLOCKED',
        allow: false,
        title: 'Skipped — Caller is in Blocklist',
        reason: `${normalized} matched primary key in blocklist_entries.`,
        icon: Ban,
        tone: 'text-[#DC2626]',
        bg: 'bg-[#FEE2E2]',
      };
    }

    if (skipSaved && isSavedContact) {
      return {
        status: 'SKIPPED_SAVED_CONTACT',
        allow: false,
        title: 'Skipped — Existing saved contact',
        reason: 'skip_saved_contacts is enabled so only unsaved leads receive follow-ups.',
        icon: Ban,
        tone: 'text-[#D97706]',
        bg: 'bg-[#FEF3C7]',
      };
    }

    if (hasPriorRecord) {
      if (sendOnceEver) {
        return {
          status: 'SKIPPED_ALREADY_SENT',
          allow: false,
          title: 'Skipped — Already sent once ever',
          reason: `contact_dispatch_log already contains ${normalized} and sendOnceEver is ON.`,
          icon: ShieldAlert,
          tone: 'text-[#DC2626]',
          bg: 'bg-[#FEE2E2]',
        };
      }
      if (daysAgo < repeatGapDays) {
        const remaining = repeatGapDays - daysAgo;
        return {
          status: 'SKIPPED_COOLDOWN',
          allow: false,
          title: `Skipped — Cooldown active (${remaining} day${remaining === 1 ? '' : 's'} left)`,
          reason: `Elapsed ${daysAgo}d < configured repeatGapDays (${repeatGapDays}d). Anti-spam guard prevented repeat message.`,
          icon: Clock,
          tone: 'text-[#D97706]',
          bg: 'bg-[#FEF3C7]',
        };
      }
    }

    const smsAllowed = smsSentToday < dailySmsCap;
    if (!smsAllowed) {
      return {
        status: 'PARTIAL_SENT',
        allow: true,
        title: 'WhatsApp only — Daily SMS limit reached',
        reason: `Daily SMS cap (${smsSentToday}/${dailySmsCap}) reached; SMS skipped as SKIPPED_DAILY_LIMIT while WhatsApp still dispatches via ${formatSim(waSimSlot, 'wa')}.`,
        icon: ShieldAlert,
        tone: 'text-[#D97706]',
        bg: 'bg-[#FEF3C7]',
      };
    }

    return {
      status: 'SENT',
      allow: true,
      title: 'Approved — Dispatch WhatsApp + SMS now',
      reason: hasPriorRecord
        ? `Cooldown satisfied (${daysAgo}d >= ${repeatGapDays}d). Routing SMS via ${formatSim(smsSimSlot, 'sms')} and WhatsApp via ${formatSim(waSimSlot, 'wa')}.`
        : `New E.164 caller ${normalized}. Routing SMS via ${formatSim(smsSimSlot, 'sms')} and WhatsApp via ${formatSim(waSimSlot, 'wa')}.`,
      icon: CheckCircle2,
      tone: 'text-[#15803D]',
      bg: 'bg-[#DCFCE7]',
    };
  }, [
    masterOn,
    callDirection,
    triggerIncoming,
    triggerOutgoing,
    triggerMissed,
    phoneInput,
    duplicateCallback,
    isBlocked,
    skipSaved,
    isSavedContact,
    hasPriorRecord,
    sendOnceEver,
    daysAgo,
    repeatGapDays,
    smsSentToday,
    dailySmsCap,
    smsSimSlot,
    waSimSlot,
  ]);

  const DecisionIcon = decision.icon;

  return (
    <section id="schema" className="py-16 lg:py-20 bg-[#F7F9FC] border-y border-[#ECEFF4]">
      <div className="max-w-6xl mx-auto px-6">
        <div className="flex flex-col md:flex-row md:items-end justify-between gap-6 mb-10">
          <div className="max-w-2xl">
            <h2
              className="font-editorial text-3xl sm:text-4xl font-semibold text-[#141A21] tracking-tight"
              style={{ textWrap: 'balance' }}
            >
              Schema Blueprint &amp; Cooldown Logic Check
            </h2>
            <p className="mt-3 text-[15px] leading-relaxed text-[#5A6270]">
              Inspect every local Drift SQLite table, Firestore user-isolation path, or
              interactively verify how the Phase 1 cooldown schema drives call-end decisions.
            </p>
          </div>

          <div className="inline-flex items-center gap-1 p-1 bg-[#E9EDF3] rounded-lg self-start shrink-0">
            {[
              { key: 'sqlite', label: 'SQLite Tables' },
              { key: 'firestore', label: 'Firestore Paths' },
              { key: 'simulator', label: 'Cooldown Tester' },
            ].map((tab) => (
              <button
                key={tab.key}
                type="button"
                onClick={() => setActiveTab(tab.key as TabKey)}
                className={`px-3.5 py-2 text-[13px] font-medium rounded-md transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                  activeTab === tab.key
                    ? 'bg-white text-[#141A21] shadow-sm'
                    : 'text-[#5A6270] hover:text-[#141A21]'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
        </div>

        {/* Tab 1: Drift SQLite Schema Tables */}
        {activeTab === 'sqlite' && (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            {DRIFT_TABLES_META.map((table) => (
              <div
                key={table.name}
                className="soft-card rounded-2xl overflow-hidden border border-[#ECEFF4] flex flex-col"
              >
                <div className="px-6 py-4 bg-[#FAFBFD] border-b border-[#ECEFF4]">
                  <div className="flex items-center justify-between gap-2">
                    <h3 className="font-mono text-[14px] font-semibold text-[#141A21]">
                      {table.name}
                    </h3>
                    <span className="text-[11px] font-mono text-[#6B7280] whitespace-nowrap shrink-0">
                      {table.columns.length} columns
                    </span>
                  </div>
                  <p className="mt-1 text-[13px] text-[#5A6270]">{table.purpose}</p>
                </div>
                <div className="divide-y divide-[#F1F5F9] flex-1">
                  {table.columns.map((col) => (
                    <div
                      key={col.name}
                      className="px-6 py-2.5 flex flex-col sm:flex-row sm:items-center justify-between gap-1 text-[12.5px]"
                    >
                      <div className="flex items-center gap-2 min-w-0">
                        <span className="font-mono font-medium text-[#141A21] truncate">
                          {col.name}
                        </span>
                        {col.key && (
                          <span className="text-[11px] font-mono text-[#E04D3A] font-semibold shrink-0">
                            {col.key}
                          </span>
                        )}
                      </div>
                      <span className="font-mono text-[11.5px] text-[#6B7280] sm:text-right shrink-0">
                        {col.type}
                      </span>
                    </div>
                  ))}
                </div>
                <div className="px-6 py-3 bg-[#FAFBFD] border-t border-[#ECEFF4] text-[11.5px] font-mono text-[#6B7280]">
                  {table.indexes.join(' · ')}
                </div>
              </div>
            ))}
          </div>
        )}

        {/* Tab 2: Firestore Isolation Paths */}
        {activeTab === 'firestore' && (
          <div className="soft-card rounded-2xl overflow-hidden border border-[#ECEFF4]">
            <div className="px-6 py-4 bg-[#FAFBFD] border-b border-[#ECEFF4] flex flex-wrap items-center justify-between gap-2">
              <span className="text-[13px] font-semibold text-[#141A21]">
                Strict Per-User Isolation Hierarchy
              </span>
              <span className="font-mono text-[12px] text-[#5A6270]">
                request.auth != null &amp;&amp; request.auth.uid == userId
              </span>
            </div>
            <div className="divide-y divide-[#ECEFF4]">
              {FIRESTORE_COLLECTIONS.map((item) => (
                <div
                  key={item.path}
                  className="px-6 py-4 grid grid-cols-1 lg:grid-cols-[1.4fr_0.6fr_1.4fr] gap-2 lg:gap-6 items-center hover:bg-[#FAFBFD] transition-colors"
                >
                  <div className="font-mono text-[13px] font-medium text-[#141A21] break-all">
                    {item.path}
                  </div>
                  <div className="text-[12px] font-medium text-[#E04D3A] whitespace-nowrap">
                    {item.mode}
                  </div>
                  <div className="text-[13px] text-[#5A6270] leading-relaxed">{item.desc}</div>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Tab 3: Interactive Cooldown Decision Tester */}
        {activeTab === 'simulator' && (
          <div className="soft-card rounded-2xl p-6 lg:p-8 border border-[#ECEFF4] grid grid-cols-1 lg:grid-cols-[1.25fr_0.95fr] gap-8">
            <div className="space-y-5">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <label className="block">
                  <span className="text-[12px] font-medium text-[#5A6270] block mb-1.5">
                    Incoming Caller (E.164)
                  </span>
                  <input
                    type="text"
                    value={phoneInput}
                    onChange={(e) => setPhoneInput(e.target.value)}
                    className="w-full px-3.5 py-2.5 rounded-lg border border-[#D8DEE6] font-mono text-[13px] text-[#141A21] focus:outline-none focus:ring-2 focus:ring-[#E04D3A]/30 focus:border-[#E04D3A]"
                    placeholder="+919876543210"
                  />
                </label>
                <label className="block">
                  <span className="text-[12px] font-medium text-[#5A6270] block mb-1.5">
                    Call Direction
                  </span>
                  <select
                    value={callDirection}
                    onChange={(e) =>
                      setCallDirection(e.target.value as 'incoming' | 'outgoing' | 'missed')
                    }
                    className="w-full px-3.5 py-2.5 rounded-lg border border-[#D8DEE6] text-[13px] text-[#141A21] bg-white focus:outline-none focus:ring-2 focus:ring-[#E04D3A]/30 focus:border-[#E04D3A]"
                  >
                    <option value="incoming">Incoming</option>
                    <option value="outgoing">Outgoing</option>
                    <option value="missed">Missed</option>
                  </select>
                </label>
                <label className="block">
                  <span className="text-[12px] font-medium text-[#5A6270] block mb-1.5">
                    Auto SMS SIM Line
                  </span>
                  <select
                    value={smsSimSlot}
                    onChange={(e) => setSmsSimSlot(e.target.value as 'default' | 'sim1' | 'sim2')}
                    className="w-full px-3.5 py-2.5 rounded-lg border border-[#D8DEE6] text-[13px] text-[#141A21] bg-white focus:outline-none focus:ring-2 focus:ring-[#E04D3A]/30 focus:border-[#E04D3A]"
                  >
                    <option value="sim1">SIM 1 (+91 98201 00001)</option>
                    <option value="sim2">SIM 2 (+91 98201 00002)</option>
                    <option value="default">System Default SIM</option>
                  </select>
                </label>
                <label className="block">
                  <span className="text-[12px] font-medium text-[#5A6270] block mb-1.5">
                    Auto WhatsApp SIM / Business Line
                  </span>
                  <select
                    value={waSimSlot}
                    onChange={(e) => setWaSimSlot(e.target.value as 'default' | 'sim1' | 'sim2')}
                    className="w-full px-3.5 py-2.5 rounded-lg border border-[#D8DEE6] text-[13px] text-[#141A21] bg-white focus:outline-none focus:ring-2 focus:ring-[#E04D3A]/30 focus:border-[#E04D3A]"
                  >
                    <option value="sim2">SIM 2 (+91 98201 00002)</option>
                    <option value="sim1">SIM 1 (+91 98201 00001)</option>
                    <option value="default">Default WhatsApp Line</option>
                  </select>
                </label>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-5 pt-2">
                <div>
                  <div className="flex justify-between text-[12px] mb-1.5">
                    <span className="font-medium text-[#5A6270]">repeatGapDays</span>
                    <span className="font-mono font-semibold text-[#141A21] tabular-nums">
                      {repeatGapDays} days
                    </span>
                  </div>
                  <input
                    type="range"
                    min={0}
                    max={30}
                    value={repeatGapDays}
                    onChange={(e) => setRepeatGapDays(Number(e.target.value))}
                    className="w-full accent-[#E04D3A]"
                  />
                </div>
                <div>
                  <div className="flex justify-between text-[12px] mb-1.5">
                    <span className="font-medium text-[#5A6270]">Days Since Last Sent</span>
                    <span className="font-mono font-semibold text-[#141A21] tabular-nums">
                      {hasPriorRecord ? `${daysAgo} days` : 'Never'}
                    </span>
                  </div>
                  <input
                    type="range"
                    min={0}
                    max={30}
                    disabled={!hasPriorRecord}
                    value={daysAgo}
                    onChange={(e) => setDaysAgo(Number(e.target.value))}
                    className="w-full accent-[#E04D3A] disabled:opacity-40"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-5">
                <div>
                  <div className="flex justify-between text-[12px] mb-1.5">
                    <span className="font-medium text-[#5A6270]">Daily SMS Sent Today</span>
                    <span className="font-mono font-semibold text-[#141A21] tabular-nums">
                      {smsSentToday} / {dailySmsCap}
                    </span>
                  </div>
                  <input
                    type="range"
                    min={0}
                    max={120}
                    value={smsSentToday}
                    onChange={(e) => setSmsSentToday(Number(e.target.value))}
                    className="w-full accent-[#E04D3A]"
                  />
                </div>
                <div>
                  <div className="flex justify-between text-[12px] mb-1.5">
                    <span className="font-medium text-[#5A6270]">Daily SMS Cap</span>
                    <span className="font-mono font-semibold text-[#141A21] tabular-nums">
                      {dailySmsCap} / day
                    </span>
                  </div>
                  <input
                    type="range"
                    min={10}
                    max={200}
                    step={10}
                    value={dailySmsCap}
                    onChange={(e) => setDailySmsCap(Number(e.target.value))}
                    className="w-full accent-[#E04D3A]"
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5 pt-2 text-[12.5px]">
                {[
                  { label: 'Master ON', checked: masterOn, toggle: () => setMasterOn(!masterOn) },
                  {
                    label: 'Prior Record',
                    checked: hasPriorRecord,
                    toggle: () => setHasPriorRecord(!hasPriorRecord),
                  },
                  {
                    label: 'Send Once Ever',
                    checked: sendOnceEver,
                    toggle: () => setSendOnceEver(!sendOnceEver),
                  },
                  {
                    label: 'Blocked Number',
                    checked: isBlocked,
                    toggle: () => setIsBlocked(!isBlocked),
                  },
                  {
                    label: 'Skip Saved',
                    checked: skipSaved,
                    toggle: () => setSkipSaved(!skipSaved),
                  },
                  {
                    label: 'Is Saved Contact',
                    checked: isSavedContact,
                    toggle: () => setIsSavedContact(!isSavedContact),
                  },
                  {
                    label: '30s Duplicate',
                    checked: duplicateCallback,
                    toggle: () => setDuplicateCallback(!duplicateCallback),
                  },
                  {
                    label: 'Trigger Incoming',
                    checked: triggerIncoming,
                    toggle: () => setTriggerIncoming(!triggerIncoming),
                  },
                  {
                    label: 'Trigger Missed',
                    checked: triggerMissed,
                    toggle: () => setTriggerMissed(!triggerMissed),
                  },
                ].map((opt) => (
                  <button
                    key={opt.label}
                    type="button"
                    onClick={opt.toggle}
                    className={`px-3 py-2 rounded-lg border text-left transition-colors cursor-pointer whitespace-nowrap truncate ${
                      opt.checked
                        ? 'bg-[#141A21] border-[#141A21] text-white'
                        : 'bg-white border-[#D8DEE6] text-[#374151] hover:bg-[#F3F4F6]'
                    }`}
                  >
                    {opt.label}
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => setTriggerOutgoing(!triggerOutgoing)}
                  className={`px-3 py-2 rounded-lg border text-left transition-colors cursor-pointer whitespace-nowrap truncate ${
                    triggerOutgoing
                      ? 'bg-[#141A21] border-[#141A21] text-white'
                      : 'bg-white border-[#D8DEE6] text-[#374151] hover:bg-[#F3F4F6]'
                  }`}
                >
                  Trigger Outgoing
                </button>
              </div>
            </div>

            {/* Decision Result Panel */}
            <div className={`rounded-2xl p-6 flex flex-col justify-between ${decision.bg}`}>
              <div>
                <div className="flex items-center gap-3 mb-4">
                  <DecisionIcon className={`w-6 h-6 ${decision.tone} shrink-0`} />
                  <span className={`font-mono text-[12px] font-semibold ${decision.tone}`}>
                    {decision.status}
                  </span>
                </div>
                <h3 className="font-editorial text-2xl font-semibold text-[#141A21] leading-snug">
                  {decision.title}
                </h3>
                <p className="mt-3 text-[14px] leading-relaxed text-[#374151]">
                  {decision.reason}
                </p>
              </div>

              <div className="mt-6 pt-4 border-t border-black/10 text-[12px] text-[#374151] space-y-1 font-mono">
                <div>1. Master switch → {masterOn ? 'PASS' : 'STOP'}</div>
                <div>2. Call direction → {callDirection.toUpperCase()}</div>
                <div>3. E.164 &amp; debounce → {duplicateCallback ? 'SKIP' : 'CHECKED'}</div>
                <div>4. Blocklist &amp; saved → {isBlocked ? 'BLOCKED' : 'CLEAR'}</div>
                <div>5. contact_dispatch_log → {hasPriorRecord ? `${daysAgo}d elapsed` : 'NEW'}</div>
                <div>6. daily_sms_counter → {smsSentToday}/{dailySmsCap}</div>
                <div>7. Routes → SMS:{smsSimSlot.toUpperCase()} · WA:{waSimSlot.toUpperCase()}</div>
              </div>
            </div>
          </div>
        )}
      </div>
    </section>
  );
}
