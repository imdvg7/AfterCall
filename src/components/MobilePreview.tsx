import { useState } from 'react';
import {
  Home,
  Layers,
  SlidersHorizontal,
  Users,
  Power,
  Plus,
  Trash2,
  FileText,
  Image as ImageIcon,
  Link2,
} from 'lucide-react';

type MobileScreen = 'home' | 'assets' | 'settings' | 'contacts';

interface PreviewAsset {
  id: string;
  type: 'text_card' | 'card_image' | 'business_link';
  title: string;
  detail: string;
  active: boolean;
}

const INITIAL_ASSETS: PreviewAsset[] = [
  {
    id: 'a1',
    type: 'text_card',
    title: 'Clinic Contact Card',
    detail: 'Thanks for calling Mehta Dental Studio. Hours: Mon–Sat, 10 AM–7 PM.',
    active: true,
  },
  {
    id: 'a2',
    type: 'text_card',
    title: 'After-Hours Greeting',
    detail: 'We are currently closed. Our team will return your call by 10 AM.',
    active: false,
  },
  {
    id: 'a3',
    type: 'card_image',
    title: 'Digital Visiting Card',
    detail: 'card_front_2026.jpg · 242 KB (compressed)',
    active: true,
  },
  {
    id: 'a4',
    type: 'business_link',
    title: 'Online Booking & Maps',
    detail: 'https://mehtadental.example/book',
    active: true,
  },
];

const INITIAL_LOGS = [
  { phone: '+91 98201 44120', time: '10:42 AM', status: 'SENT', channel: 'WhatsApp + SMS' },
  { phone: '+91 98201 44120', time: '11:05 AM', status: 'SKIPPED_COOLDOWN', channel: '5d gap active' },
  { phone: '+91 99110 88204', time: '11:18 AM', status: 'SKIPPED_BLOCKED', channel: 'Blocklist match' },
  { phone: '+91 97650 31908', time: '11:44 AM', status: 'SENT', channel: 'WhatsApp + SMS' },
];

export function MobilePreview() {
  const [screen, setScreen] = useState<MobileScreen>('home');
  const [masterOn, setMasterOn] = useState(true);
  const [assets, setAssets] = useState<PreviewAsset[]>(INITIAL_ASSETS);
  const [repeatGapDays, setRepeatGapDays] = useState(5);
  const [sendOnceEver, setSendOnceEver] = useState(false);
  const [dailyCap, setDailyCap] = useState(100);
  const [incomingOn, setIncomingOn] = useState(true);
  const [outgoingOn, setOutgoingOn] = useState(false);
  const [missedOn, setMissedOn] = useState(true);
  const [whatsappOn, setWhatsappOn] = useState(true);
  const [smsOn, setSmsOn] = useState(true);
  const [smsSim, setSmsSim] = useState<'default' | 'sim1' | 'sim2'>('sim1');
  const [waSim, setWaSim] = useState<'default' | 'sim1' | 'sim2'>('sim2');
  const [waPackage, setWaPackage] = useState<'com.whatsapp' | 'com.whatsapp.w4b'>('com.whatsapp.w4b');
  const [skipSaved, setSkipSaved] = useState(false);
  const [blocklist, setBlocklist] = useState<string[]>([
    '+919911088204',
    '+919820001010',
  ]);
  const [newBlocked, setNewBlocked] = useState('');

  const activeAssetCount = assets.filter((a) => a.active).length;

  const toggleAsset = (id: string) => {
    setAssets((prev) =>
      prev.map((item) => (item.id === id ? { ...item, active: !item.active } : item)),
    );
  };

  const addBlocked = () => {
    const cleaned = newBlocked.replace(/\s+/g, '');
    if (!cleaned.startsWith('+') || cleaned.length < 8) return;
    if (!blocklist.includes(cleaned)) {
      setBlocklist((prev) => [cleaned, ...prev]);
    }
    setNewBlocked('');
  };

  const removeBlocked = (phone: string) => {
    setBlocklist((prev) => prev.filter((p) => p !== phone));
  };

  return (
    <section id="preview" className="py-16 lg:py-20 bg-[#FFFAF7]">
      <div className="max-w-6xl mx-auto px-6 grid grid-cols-1 lg:grid-cols-[1fr_410px] gap-12 items-center">
        <div>
          <p className="text-[13px] font-medium text-[#E04D3A] mb-2">
            Target UI Preview · Phase 5 Scope
          </p>
          <h2
            className="font-editorial text-3xl sm:text-4xl font-semibold text-[#141A21] tracking-tight"
            style={{ textWrap: 'balance' }}
          >
            Minimal 4-Screen Mobile Experience
          </h2>
          <p className="mt-4 text-[15px] leading-relaxed text-[#5A6270] max-w-xl">
            Click through the interactive preview to verify how Phase 1&apos;s Drift tables
            map directly to the final clutter-free Material 3 mobile screens—Home, Assets,
            Rules &amp; Settings, and Contacts &amp; Account.
          </p>

          <div className="mt-8 grid grid-cols-1 sm:grid-cols-2 gap-4 max-w-xl">
            {[
              {
                id: 'home' as const,
                title: '1. Home',
                desc: 'Master ON/OFF kill switch, daily stats, and recent SENT / SKIPPED log.',
              },
              {
                id: 'assets' as const,
                title: '2. Assets',
                desc: 'Toggle which Text Cards, compressed Card Images, and Links auto-send.',
              },
              {
                id: 'settings' as const,
                title: '3. Rules & Settings',
                desc: 'Repeat gap days slider, call triggers, WhatsApp/SMS switches, daily cap.',
              },
              {
                id: 'contacts' as const,
                title: '4. Contacts & Account',
                desc: 'E.164 blocklist management, Skip Saved Contacts, and logout controls.',
              },
            ].map((item) => (
              <button
                key={item.id}
                type="button"
                onClick={() => setScreen(item.id)}
                className={`p-4 rounded-xl text-left transition-all cursor-pointer border ${
                  screen === item.id
                    ? 'bg-white border-[#141A21] shadow-sm'
                    : 'bg-white/60 border-[#ECE6E1] hover:bg-white'
                }`}
              >
                <div className="text-[14px] font-semibold text-[#141A21]">{item.title}</div>
                <div className="mt-1 text-[13px] text-[#5A6270] leading-relaxed">
                  {item.desc}
                </div>
              </button>
            ))}
          </div>
        </div>

        {/* Clean interactive phone frame */}
        <div className="mx-auto w-full max-w-[360px] rounded-[36px] bg-[#141A21] p-2.5 shadow-[0_32px_64px_-24px_rgba(20,26,33,0.35)]">
          <div className="rounded-[28px] bg-[#F7F9FC] overflow-hidden flex flex-col h-[640px]">
            {/* Phone top bar */}
            <div className="px-5 pt-5 pb-3 bg-white border-b border-[#ECEFF4] flex items-center justify-between">
              <span className="font-editorial text-[18px] font-semibold text-[#141A21]">
                AfterCall
              </span>
              <span className="text-[11px] text-[#5A6270] tabular-nums">
                {activeAssetCount} active · {repeatGapDays}d gap
              </span>
            </div>

            {/* Phone screen content */}
            <div className="flex-1 overflow-y-auto p-4 space-y-4">
              {screen === 'home' && (
                <>
                  <button
                    type="button"
                    onClick={() => setMasterOn(!masterOn)}
                    className={`w-full rounded-2xl p-5 flex items-center justify-between transition-colors cursor-pointer ${
                      masterOn ? 'bg-[#141A21] text-white' : 'bg-white text-[#141A21] border border-[#E2E8F0]'
                    }`}
                  >
                    <div className="text-left">
                      <div className="text-[12px] opacity-75">Master Automation</div>
                      <div className="text-[20px] font-semibold mt-0.5">
                        {masterOn ? 'Active' : 'Paused'}
                      </div>
                    </div>
                    <div
                      className={`w-12 h-12 rounded-full flex items-center justify-center ${
                        masterOn ? 'bg-[#E04D3A] text-white' : 'bg-[#F1F5F9] text-[#64748B]'
                      }`}
                    >
                      <Power className="w-5 h-5" />
                    </div>
                  </button>

                  <div className="grid grid-cols-3 gap-2.5">
                    <div className="bg-white rounded-xl p-3 border border-[#ECEFF4]">
                      <div className="text-[11px] text-[#5A6270]">Sent Today</div>
                      <div className="text-[20px] font-semibold text-[#141A21] tabular-nums mt-0.5">
                        18
                      </div>
                    </div>
                    <div className="bg-white rounded-xl p-3 border border-[#ECEFF4]">
                      <div className="text-[11px] text-[#5A6270]">Cooldown</div>
                      <div className="text-[20px] font-semibold text-[#141A21] tabular-nums mt-0.5">
                        7
                      </div>
                    </div>
                    <div className="bg-white rounded-xl p-3 border border-[#ECEFF4]">
                      <div className="text-[11px] text-[#5A6270]">SMS Left</div>
                      <div className="text-[20px] font-semibold text-[#141A21] tabular-nums mt-0.5">
                        {Math.max(0, dailyCap - 18)}
                      </div>
                    </div>
                  </div>

                  <div>
                    <div className="text-[12px] font-semibold text-[#141A21] mb-2">
                      Recent Activity
                    </div>
                    <div className="bg-white rounded-xl border border-[#ECEFF4] divide-y divide-[#F1F5F9]">
                      {INITIAL_LOGS.map((log, idx) => (
                        <div key={idx} className="px-3.5 py-3 flex items-center justify-between gap-2">
                          <div className="min-w-0">
                            <div className="font-mono text-[12px] text-[#141A21] truncate tabular-nums">
                              {log.phone}
                            </div>
                            <div className="text-[11px] text-[#5A6270]">
                              {log.time} · {log.channel}
                            </div>
                          </div>
                          <span
                            className={`text-[10.5px] font-mono font-semibold shrink-0 ${
                              log.status === 'SENT' ? 'text-[#15803D]' : 'text-[#D97706]'
                            }`}
                          >
                            {log.status === 'SENT' ? 'SENT' : 'SKIP'}
                          </span>
                        </div>
                      ))}
                    </div>
                  </div>
                </>
              )}

              {screen === 'assets' && (
                <div className="space-y-3">
                  <div className="text-[12px] text-[#5A6270]">
                    Toggle active items sent automatically when a call ends.
                  </div>
                  {assets.map((asset) => {
                    const Icon =
                      asset.type === 'text_card'
                        ? FileText
                        : asset.type === 'card_image'
                          ? ImageIcon
                          : Link2;
                    return (
                      <div
                        key={asset.id}
                        className="bg-white rounded-xl p-3.5 border border-[#ECEFF4] flex items-start gap-3"
                      >
                        <div className="w-9 h-9 rounded-full bg-[#FFF2EE] flex items-center justify-center shrink-0">
                          <Icon className="w-4 h-4 text-[#E04D3A]" />
                        </div>
                        <div className="min-w-0 flex-1">
                          <div className="text-[13px] font-semibold text-[#141A21] truncate">
                            {asset.title}
                          </div>
                          <div className="text-[11.5px] text-[#5A6270] line-clamp-2 mt-0.5">
                            {asset.detail}
                          </div>
                        </div>
                        <button
                          type="button"
                          onClick={() => toggleAsset(asset.id)}
                          aria-label={`Toggle ${asset.title}`}
                          className={`w-10 h-6 rounded-full transition-colors relative shrink-0 cursor-pointer ${
                            asset.active ? 'bg-[#E04D3A]' : 'bg-[#CBD5E1]'
                          }`}
                        >
                          <span
                            className={`absolute top-1 w-4 h-4 rounded-full bg-white transition-transform ${
                              asset.active ? 'left-5' : 'left-1'
                            }`}
                          />
                        </button>
                      </div>
                    );
                  })}
                </div>
              )}

              {screen === 'settings' && (
                <div className="space-y-3.5">
                  <div className="bg-white rounded-xl p-4 border border-[#ECEFF4] space-y-3">
                    <div className="flex items-center justify-between text-[13px]">
                      <span className="font-semibold text-[#141A21]">Repeat Gap Interval</span>
                      <span className="font-mono text-[#E04D3A] font-semibold tabular-nums">
                        {sendOnceEver ? 'Once ever' : `${repeatGapDays} days`}
                      </span>
                    </div>
                    <input
                      type="range"
                      min={0}
                      max={30}
                      disabled={sendOnceEver}
                      value={repeatGapDays}
                      onChange={(e) => setRepeatGapDays(Number(e.target.value))}
                      className="w-full accent-[#E04D3A] disabled:opacity-40"
                    />
                    <label className="flex items-center justify-between text-[12.5px] text-[#374151] cursor-pointer">
                      <span>Send Only Once Ever</span>
                      <input
                        type="checkbox"
                        checked={sendOnceEver}
                        onChange={(e) => setSendOnceEver(e.target.checked)}
                        className="accent-[#E04D3A] w-4 h-4"
                      />
                    </label>
                  </div>

                  <div className="bg-white rounded-xl p-4 border border-[#ECEFF4] space-y-2.5 text-[12.5px]">
                    <div className="font-semibold text-[#141A21] mb-1">Call Triggers</div>
                    {[
                      { label: 'Incoming Calls', val: incomingOn, set: setIncomingOn },
                      { label: 'Outgoing Calls', val: outgoingOn, set: setOutgoingOn },
                      { label: 'Missed Calls', val: missedOn, set: setMissedOn },
                    ].map((row) => (
                      <label
                        key={row.label}
                        className="flex items-center justify-between text-[#374151] cursor-pointer"
                      >
                        <span>{row.label}</span>
                        <input
                          type="checkbox"
                          checked={row.val}
                          onChange={(e) => row.set(e.target.checked)}
                          className="accent-[#E04D3A] w-4 h-4"
                        />
                      </label>
                    ))}
                  </div>

                  <div className="bg-white rounded-xl p-4 border border-[#ECEFF4] space-y-3 text-[12.5px]">
                    <div className="font-semibold text-[#141A21]">Channels &amp; Independent SIMs</div>

                    <div className="space-y-1.5">
                      <label className="flex items-center justify-between text-[#374151] cursor-pointer">
                        <span>Standard SMS Channel</span>
                        <input
                          type="checkbox"
                          checked={smsOn}
                          onChange={(e) => setSmsOn(e.target.checked)}
                          className="accent-[#E04D3A] w-4 h-4"
                        />
                      </label>
                      {smsOn && (
                        <select
                          value={smsSim}
                          onChange={(e) => setSmsSim(e.target.value as 'default' | 'sim1' | 'sim2')}
                          aria-label="SMS SIM selection"
                          className="w-full px-2.5 py-1.5 rounded-lg border border-[#D8DEE6] text-[11.5px] bg-[#FAFBFD] text-[#141A21] focus:outline-none focus:border-[#E04D3A]"
                        >
                          <option value="sim1">SMS SIM 1 · +91 98201 00001</option>
                          <option value="sim2">SMS SIM 2 · +91 98201 00002</option>
                          <option value="default">System Default SIM</option>
                        </select>
                      )}
                    </div>

                    <div className="space-y-1.5 pt-1 border-t border-[#F1F5F9]">
                      <label className="flex items-center justify-between text-[#374151] cursor-pointer">
                        <span>Auto WhatsApp Channel</span>
                        <input
                          type="checkbox"
                          checked={whatsappOn}
                          onChange={(e) => setWhatsappOn(e.target.checked)}
                          className="accent-[#E04D3A] w-4 h-4"
                        />
                      </label>
                      {whatsappOn && (
                        <>
                          <select
                            value={waSim}
                            onChange={(e) => setWaSim(e.target.value as 'default' | 'sim1' | 'sim2')}
                            aria-label="WhatsApp SIM selection"
                            className="w-full px-2.5 py-1.5 rounded-lg border border-[#D8DEE6] text-[11.5px] bg-[#FAFBFD] text-[#141A21] focus:outline-none focus:border-[#E04D3A]"
                          >
                            <option value="sim2">WhatsApp SIM 2 · +91 98201 00002</option>
                            <option value="sim1">WhatsApp SIM 1 · +91 98201 00001</option>
                            <option value="default">Default WhatsApp Line</option>
                          </select>
                          <div className="grid grid-cols-2 gap-1.5">
                            <button
                              type="button"
                              onClick={() => setWaPackage('com.whatsapp')}
                              className={`py-1 rounded text-[11px] font-medium cursor-pointer border ${
                                waPackage === 'com.whatsapp'
                                  ? 'bg-[#141A21] border-[#141A21] text-white'
                                  : 'bg-white border-[#D8DEE6] text-[#5A6270]'
                              }`}
                            >
                              WhatsApp
                            </button>
                            <button
                              type="button"
                              onClick={() => setWaPackage('com.whatsapp.w4b')}
                              className={`py-1 rounded text-[11px] font-medium cursor-pointer border ${
                                waPackage === 'com.whatsapp.w4b'
                                  ? 'bg-[#141A21] border-[#141A21] text-white'
                                  : 'bg-white border-[#D8DEE6] text-[#5A6270]'
                              }`}
                            >
                              WA Business
                            </button>
                          </div>
                        </>
                      )}
                    </div>

                    <div className="pt-1 border-t border-[#F1F5F9]">
                      <div className="flex justify-between text-[12px] text-[#5A6270] mb-1">
                        <span>Daily SMS Safety Cap</span>
                        <span className="font-mono tabular-nums text-[#141A21]">{dailyCap}/day</span>
                      </div>
                      <input
                        type="range"
                        min={20}
                        max={200}
                        step={10}
                        value={dailyCap}
                        onChange={(e) => setDailyCap(Number(e.target.value))}
                        className="w-full accent-[#E04D3A]"
                      />
                    </div>
                  </div>
                </div>
              )}

              {screen === 'contacts' && (
                <div className="space-y-3.5">
                  <div className="bg-white rounded-xl p-3.5 border border-[#ECEFF4] flex items-center justify-between text-[12.5px]">
                    <span className="text-[#141A21] font-medium">Skip Saved Contacts</span>
                    <input
                      type="checkbox"
                      checked={skipSaved}
                      onChange={(e) => setSkipSaved(e.target.checked)}
                      className="accent-[#E04D3A] w-4 h-4"
                    />
                  </div>

                  <div className="bg-white rounded-xl p-3.5 border border-[#ECEFF4]">
                    <div className="text-[12px] font-semibold text-[#141A21] mb-2">
                      Blocklist (E.164)
                    </div>
                    <div className="flex gap-2 mb-3">
                      <input
                        type="text"
                        value={newBlocked}
                        onChange={(e) => setNewBlocked(e.target.value)}
                        placeholder="+919800012345"
                        className="flex-1 min-w-0 px-2.5 py-1.5 rounded-lg border border-[#D8DEE6] font-mono text-[12px] focus:outline-none focus:border-[#E04D3A]"
                      />
                      <button
                        type="button"
                        onClick={addBlocked}
                        className="px-2.5 py-1.5 rounded-lg bg-[#141A21] text-white cursor-pointer shrink-0"
                        aria-label="Add blocked number"
                      >
                        <Plus className="w-4 h-4" />
                      </button>
                    </div>
                    <div className="divide-y divide-[#F1F5F9]">
                      {blocklist.map((phone) => (
                        <div
                          key={phone}
                          className="py-2 flex items-center justify-between text-[12px]"
                        >
                          <span className="font-mono text-[#141A21] tabular-nums">{phone}</span>
                          <button
                            type="button"
                            onClick={() => removeBlocked(phone)}
                            className="p-1 text-[#9CA3AF] hover:text-[#DC2626] cursor-pointer"
                            aria-label={`Remove ${phone}`}
                          >
                            <Trash2 className="w-3.5 h-3.5" />
                          </button>
                        </div>
                      ))}
                    </div>
                  </div>
                </div>
              )}
            </div>

            {/* Bottom 4-tab mobile navigation */}
            <nav className="grid grid-cols-4 bg-white border-t border-[#ECEFF4] h-16 shrink-0">
              {[
                { key: 'home' as const, label: 'Home', icon: Home },
                { key: 'assets' as const, label: 'Assets', icon: Layers },
                { key: 'settings' as const, label: 'Rules', icon: SlidersHorizontal },
                { key: 'contacts' as const, label: 'Contacts', icon: Users },
              ].map((tab) => {
                const Icon = tab.icon;
                const active = screen === tab.key;
                return (
                  <button
                    key={tab.key}
                    type="button"
                    onClick={() => setScreen(tab.key)}
                    className={`flex flex-col items-center justify-center gap-1 text-[10.5px] font-medium cursor-pointer transition-colors ${
                      active ? 'text-[#E04D3A]' : 'text-[#64748B] hover:text-[#141A21]'
                    }`}
                  >
                    <Icon className="w-5 h-5" strokeWidth={active ? 2.2 : 1.7} />
                    <span>{tab.label}</span>
                  </button>
                );
              })}
            </nav>
          </div>
        </div>
      </div>
    </section>
  );
}
