import { useState } from 'react';
import {
  Zap,
  Lightbulb,
  Code2,
  Headphones,
  MessageSquareText,
  Settings2,
  Ban,
  Repeat,
  ShieldCheck,
  LayoutGrid,
  X,
} from 'lucide-react';

interface PillarItem {
  id: string;
  title: string;
  description: string;
  iconBg: string;
  iconColor: string;
  icon: typeof Zap;
  offsetClass: string;
  phase1Mapping: string;
  platformNote: string;
}

const VALUE_PILLARS: PillarItem[] = [
  {
    id: 'instant-response',
    title: 'Instant Response',
    description:
      'Reply to customers automatically the moment a call ends with SMS or WhatsApp messages—no waiting, no delays.',
    iconBg: 'bg-[#FFF2CC]',
    iconColor: 'text-[#E5A910]',
    icon: Zap,
    offsetClass: 'lg:mt-0',
    phase1Mapping:
      'Backed by local Drift table automation_settings_cache (id = 1) so call-end reads complete in under 2 ms offline without waiting for Firestore.',
    platformNote:
      'Android triggers via BroadcastReceiver into WorkManager; iOS uses compliant VoIP webhooks or CallKit + Shortcuts.',
  },
  {
    id: 'professional-messaging',
    title: 'Professional Messaging',
    description:
      'Send consistent, branded contact cards, images, and booking links after every call to maintain a trustworthy business presence.',
    iconBg: 'bg-[#E6FBD8]',
    iconColor: 'text-[#5DBB2E]',
    icon: Lightbulb,
    offsetClass: 'lg:mt-7',
    phase1Mapping:
      'message_assets stores multiple variants of text_card, card_image (compressed <= 500 KB), and business_link items with individual is_active switches.',
    platformNote:
      'SMS appends a hosted image URL fallback so recipients can view contact cards without MMS failures.',
  },
  {
    id: 'higher-conversions',
    title: 'Higher Conversions',
    description:
      'Quick, disciplined follow-ups build trust, avoid annoying repeat messages, and convert more callers into booked leads.',
    iconBg: 'bg-[#E0F2FF]',
    iconColor: 'text-[#0EA5E9]',
    icon: Code2,
    offsetClass: 'lg:mt-2',
    phase1Mapping:
      'contact_dispatch_log enforces your repeatGapDays cooldown window (0–365 days) or Send Only Once Ever rule before any channel sends.',
    platformNote:
      'Synced to /users/{uid}/contact_dispatch_log so multi-device and cloud webhook sends stay consistent.',
  },
  {
    id: 'time-saving',
    title: 'Time Saving Automation',
    description:
      'Eliminate manual follow-up messaging completely. Background rules decide, send, and audit every call automatically.',
    iconBg: 'bg-[#FFE6E3]',
    iconColor: 'text-[#E04D3A]',
    icon: Headphones,
    offsetClass: 'lg:mt-9',
    phase1Mapping:
      'dispatch_history_log records every SENT and SKIPPED_* event with exact timestamps and human-readable reasons for the Home activity feed.',
    platformNote:
      'Event-driven only: zero polling timers, zero continuous background threads, zero persistent wake locks.',
  },
];

interface SuiteFeature {
  title: string;
  description: string;
  iconBg: string;
  iconColor: string;
  icon: typeof MessageSquareText;
  schemaRef: string;
}

const SUITE_FEATURES: SuiteFeature[] = [
  {
    title: 'Auto SMS After Call',
    description:
      'Send automatic SMS directly from your mobile number on Android or Cloud SMS API, protected by an editable daily 100 SMS safety cap.',
    iconBg: 'bg-[#FFE6E3]',
    iconColor: 'text-[#E04D3A]',
    icon: MessageSquareText,
    schemaRef: 'daily_sms_counter · preferred_sim_slot',
  },
  {
    title: 'Auto WhatsApp Messages',
    description:
      'Deliver active text cards, compressed contact card images, and business links via the official WhatsApp Business Cloud API.',
    iconBg: 'bg-[#E6FBD8]',
    iconColor: 'text-[#5DBB2E]',
    icon: Settings2,
    schemaRef: 'message_assets · storage.rules (<= 500 KB)',
  },
  {
    title: 'Block Contacts',
    description:
      'Exclude unwanted, personal, or internal numbers—or skip all saved contacts—using normalized E.164 matching.',
    iconBg: 'bg-[#DCF1FF]',
    iconColor: 'text-[#0EA5E9]',
    icon: Ban,
    schemaRef: 'blocklist_entries (PK: phone_e164)',
  },
  {
    title: 'Repeat Message Control',
    description:
      'Set an editable gap interval in days (default 5) or send strictly once ever so repeat callers are never spammed.',
    iconBg: 'bg-[#FFF2CC]',
    iconColor: 'text-[#E5A910]',
    icon: Repeat,
    schemaRef: 'contact_dispatch_log · repeat_gap_days',
  },
  {
    title: 'Strict Data Isolation',
    description:
      'Every user profile, asset, blocklist, and dispatch log lives strictly under /users/{uid}/... protected by Firebase security rules.',
    iconBg: 'bg-[#E9E7FF]',
    iconColor: 'text-[#6366F1]',
    icon: ShieldCheck,
    schemaRef: 'firestore.rules · storage.rules',
  },
  {
    title: 'Background Automation',
    description:
      'Event-driven OS triggers with 30-second debounce locks prevent duplicate messages while preserving battery life.',
    iconBg: 'bg-[#FFE4F1]',
    iconColor: 'text-[#EC4899]',
    icon: LayoutGrid,
    schemaRef: 'debounce_locks · WAL SQLite mode',
  },
];

export function OverviewSuite() {
  const [selectedPillar, setSelectedPillar] = useState<PillarItem | null>(null);

  return (
    <div id="overview">
      {/* Band 1: Warm ivory staggered 4-card editorial strip */}
      <section className="py-16 lg:py-20 bg-[#FFFAF7]">
        <div className="max-w-6xl mx-auto px-6">
          <div className="text-center max-w-2xl mx-auto mb-14">
            <h2
              className="font-editorial text-3xl sm:text-4xl font-semibold text-[#141A21] tracking-tight"
              style={{ textWrap: 'balance' }}
            >
              Why Auto Message After Call Matters
            </h2>
            <p className="mt-4 text-[15px] leading-relaxed text-[#5A6270]">
              Smart follow-ups after every call help businesses respond faster, look
              professional, and convert more customers automatically—grounded in strict
              offline-first schema design.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 items-start">
            {VALUE_PILLARS.map((pillar) => {
              const Icon = pillar.icon;
              return (
                <article
                  key={pillar.id}
                  className={`soft-card soft-card-hover rounded-2xl p-7 flex flex-col min-h-[280px] ${pillar.offsetClass}`}
                >
                  <div className="flex justify-end mb-6">
                    <div
                      className={`w-14 h-14 rounded-full ${pillar.iconBg} flex items-center justify-center`}
                    >
                      <Icon className={`w-6 h-6 ${pillar.iconColor}`} strokeWidth={1.65} />
                    </div>
                  </div>
                  <h3 className="font-editorial text-xl font-semibold text-[#141A21] leading-snug mb-3">
                    {pillar.title}
                  </h3>
                  <p className="text-[14px] leading-relaxed text-[#5A6270] flex-1">
                    {pillar.description}
                  </p>
                  <button
                    type="button"
                    onClick={() => setSelectedPillar(pillar)}
                    className="mt-6 self-start text-[13px] font-medium text-[#E04D3A] hover:text-[#C93D2B] underline-offset-4 hover:underline transition-colors cursor-pointer whitespace-nowrap shrink-0"
                  >
                    learn more
                  </button>
                </article>
              );
            })}
          </div>
        </div>
      </section>

      {/* Band 2: Cool white 6-card suite grid */}
      <section className="py-16 lg:py-20 bg-[#F7F9FC] border-y border-[#ECEFF4]">
        <div className="max-w-6xl mx-auto px-6">
          <div className="text-center max-w-2xl mx-auto mb-14">
            <h2
              className="font-editorial text-3xl sm:text-4xl font-semibold text-[#141A21] tracking-tight"
              style={{ textWrap: 'balance' }}
            >
              Complete Post-Call Communication Suite
            </h2>
            <p className="mt-4 text-[15px] leading-relaxed text-[#5A6270]">
              Every capability below is already modeled in Phase 1&apos;s Firestore security
              rules, Firebase Storage limits, and local Drift SQLite database.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {SUITE_FEATURES.map((item) => {
              const Icon = item.icon;
              return (
                <article
                  key={item.title}
                  className="soft-card rounded-2xl p-7 flex gap-5 items-start"
                >
                  <div
                    className={`w-12 h-12 rounded-full ${item.iconBg} flex items-center justify-center shrink-0`}
                  >
                    <Icon className={`w-5 h-5 ${item.iconColor}`} strokeWidth={1.65} />
                  </div>
                  <div className="min-w-0">
                    <h3 className="font-editorial text-[19px] font-semibold text-[#141A21] leading-snug">
                      {item.title}
                    </h3>
                    <p className="mt-2.5 text-[14px] leading-relaxed text-[#5A6270]">
                      {item.description}
                    </p>
                    <p className="mt-4 text-[12px] font-mono text-[#6B7280] truncate">
                      {item.schemaRef}
                    </p>
                  </div>
                </article>
              );
            })}
          </div>
        </div>
      </section>

      {/* Lightweight inline detail modal when clicking "learn more" */}
      {selectedPillar && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-[#141A21]/40 backdrop-blur-[2px] p-4"
          onClick={() => setSelectedPillar(null)}
        >
          <div
            className="soft-card rounded-2xl max-w-lg w-full p-7 relative"
            onClick={(e) => e.stopPropagation()}
            role="dialog"
            aria-modal="true"
            aria-labelledby="pillar-modal-title"
          >
            <button
              type="button"
              onClick={() => setSelectedPillar(null)}
              className="absolute top-5 right-5 p-2 rounded-lg text-[#5A6270] hover:bg-[#F3F4F6] hover:text-[#141A21] transition-colors cursor-pointer"
              aria-label="Close detail"
            >
              <X className="w-4 h-4" />
            </button>
            <div className="flex items-center gap-4 mb-5">
              <div
                className={`w-12 h-12 rounded-full ${selectedPillar.iconBg} flex items-center justify-center shrink-0`}
              >
                <selectedPillar.icon
                  className={`w-5 h-5 ${selectedPillar.iconColor}`}
                  strokeWidth={1.65}
                />
              </div>
              <div>
                <p className="text-[12px] text-[#5A6270]">Phase 1 Architecture Note</p>
                <h3
                  id="pillar-modal-title"
                  className="font-editorial text-2xl font-semibold text-[#141A21]"
                >
                  {selectedPillar.title}
                </h3>
              </div>
            </div>
            <p className="text-[14px] leading-relaxed text-[#374151] mb-4">
              {selectedPillar.description}
            </p>
            <div className="space-y-3 pt-4 border-t border-[#ECEFF4] text-[13px] leading-relaxed">
              <div>
                <span className="font-semibold text-[#141A21]">Phase 1 Schema: </span>
                <span className="text-[#5A6270]">{selectedPillar.phase1Mapping}</span>
              </div>
              <div>
                <span className="font-semibold text-[#141A21]">Platform Strategy: </span>
                <span className="text-[#5A6270]">{selectedPillar.platformNote}</span>
              </div>
            </div>
            <div className="mt-6 flex justify-end">
              <button
                type="button"
                onClick={() => setSelectedPillar(null)}
                className="px-4 py-2 text-[13px] font-medium text-white bg-[#141A21] rounded-lg hover:bg-[#232C36] transition-colors cursor-pointer whitespace-nowrap shrink-0"
              >
                Close
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
