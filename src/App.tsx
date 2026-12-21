import { Download } from 'lucide-react';
import { PHASE1_FILES, ROADMAP_PHASES } from './data/phase1Data';
import { OverviewSuite } from './components/OverviewSuite';
import { Phase1Explorer } from './components/Phase1Explorer';
import { SchemaWorkbench } from './components/SchemaWorkbench';
import { MobilePreview } from './components/MobilePreview';

function exportPhase1Bundle() {
  const sections = PHASE1_FILES.map(
    (f) => `## File: ${f.path}\n\n\`\`\`${f.language}\n${f.content.trimEnd()}\n\`\`\`\n`,
  );
  const fullMarkdown = [
    '# AfterCall — Complete 100% Offline Flutter + Android Kotlin Project (Phases 1–5)\n',
    'Ready for Git export and standalone offline Android APK build (`flutter build apk --release`). Zero Firebase server required.\n',
    ...sections,
  ].join('\n---\n\n');

  const blob = new Blob([fullMarkdown], { type: 'text/markdown;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'aftercall-offline-complete-v1.md';
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export default function App() {
  return (
    <div className="min-h-screen bg-[#FFFAF7] text-[#141A21] flex flex-col">
      {/* Strict 3-zone Top Bar Contract */}
      <header className="sticky top-0 z-40 bg-[#FFFAF7]/90 backdrop-blur-md border-b border-[#EBE6E2]">
        <div className="max-w-6xl mx-auto px-6 h-16 flex items-center justify-between gap-8">
          <a
            href="#top"
            className="font-editorial text-[22px] font-semibold tracking-tight text-[#141A21] whitespace-nowrap shrink-0"
          >
            AfterCall
          </a>

          <nav className="hidden md:flex items-center gap-7 text-[14px] font-medium text-[#5A6270]">
            <a
              href="#overview"
              className="hover:text-[#141A21] transition-colors whitespace-nowrap shrink-0"
            >
              Overview
            </a>
            <a
              href="#files"
              className="hover:text-[#141A21] transition-colors whitespace-nowrap shrink-0"
            >
              Phase 1 Files
            </a>
            <a
              href="#schema"
              className="hover:text-[#141A21] transition-colors whitespace-nowrap shrink-0"
            >
              Data Schema
            </a>
            <a
              href="#preview"
              className="hover:text-[#141A21] transition-colors whitespace-nowrap shrink-0"
            >
              Mobile Preview
            </a>
          </nav>

          <div className="flex items-center shrink-0">
            <button
              type="button"
              onClick={exportPhase1Bundle}
              className="inline-flex items-center gap-2 px-4 py-2 text-[13px] font-medium text-white bg-[#E04D3A] hover:bg-[#C93D2B] rounded-lg transition-colors cursor-pointer whitespace-nowrap shrink-0"
            >
              <Download className="w-3.5 h-3.5" />
              Export Bundle
            </button>
          </div>
        </div>
      </header>

      <main id="top" className="flex-1">
        {/* Hero & Phase 1 Architecture Gate */}
        <section className="pt-14 pb-12 lg:pt-20 lg:pb-16 bg-[#FFFAF7] border-b border-[#EFEAE5]">
          <div className="max-w-6xl mx-auto px-6">
            <div className="max-w-3xl mx-auto text-center">
              <p className="text-[13px] font-medium text-[#E04D3A] mb-3">
                All 5 Phases Complete · {PHASE1_FILES.length} Files · 100% Offline On-Phone APK
              </p>
              <h1
                className="font-editorial text-4xl sm:text-5xl font-semibold text-[#141A21] tracking-tight leading-[1.12]"
                style={{ textWrap: 'balance' }}
              >
                Automated Post-Call Messaging Architecture &amp; Offline APK
              </h1>
              <p className="mt-5 text-[16px] leading-relaxed text-[#5A6270] max-w-2xl mx-auto">
                Runs completely inside your phone with zero server or Firebase setup—pairing
                local Drift SQLite, independent dual-SIM SMS and WhatsApp/WA Business line
                routing, an event-driven Kotlin WorkManager engine, and anti-spam cooldown rules.
              </p>
              <div className="mt-8 flex flex-wrap items-center justify-center gap-3">
                <a
                  href="#files"
                  className="px-5 py-2.5 text-[14px] font-medium text-white bg-[#141A21] hover:bg-[#232C36] rounded-lg transition-colors whitespace-nowrap shrink-0"
                >
                  Inspect Phase 1 Files
                </a>
                <a
                  href="#schema"
                  className="px-5 py-2.5 text-[14px] font-medium text-[#141A21] bg-white border border-[#DED8D3] hover:bg-[#FAF6F3] rounded-lg transition-colors whitespace-nowrap shrink-0"
                >
                  Test Cooldown Logic
                </a>
              </div>
            </div>

            {/* Clean 5-phase horizontal execution track */}
            <div className="mt-14 pt-8 border-t border-[#EBE6E2] grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-6">
              {ROADMAP_PHASES.map((item) => (
                <div key={item.phase} className="min-w-0">
                  <div className="flex items-center justify-between gap-2 text-[12px] mb-1.5">
                    <span className="font-mono font-semibold text-[#141A21]">
                      {item.phase}
                    </span>
                    <span
                      className={
                        item.status === 'Completed'
                          ? 'text-[#15803D] font-medium'
                          : item.status === 'Awaiting Confirmation'
                            ? 'text-[#E04D3A] font-medium'
                            : 'text-[#6B7280]'
                      }
                    >
                      {item.status}
                    </span>
                  </div>
                  <div className="text-[14px] font-semibold text-[#141A21] leading-snug">
                    {item.title}
                  </div>
                  <p className="mt-1 text-[12.5px] leading-relaxed text-[#5A6270]">
                    {item.detail}
                  </p>
                </div>
              ))}
            </div>
          </div>
        </section>

        <OverviewSuite />
        <Phase1Explorer />
        <SchemaWorkbench />
        <MobilePreview />
      </main>

      <footer className="bg-white border-t border-[#ECEFF4] py-8">
        <div className="max-w-6xl mx-auto px-6 flex flex-col sm:flex-row items-center justify-between gap-3 text-[13px] text-[#5A6270]">
          <span>AfterCall Complete Offline Project · Phases 1–5 of 5 delivered (Zero server required)</span>
          <span>Export via GitHub or Export Bundle, then run flutter pub get, build_runner, and flutter build apk --release.</span>
        </div>
      </footer>
    </div>
  );
}
