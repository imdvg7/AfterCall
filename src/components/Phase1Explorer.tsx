import { useMemo, useState } from 'react';
import {
  FileCode2,
  Folder,
  Copy,
  Check,
  Download,
  FileText,
  Shield,
  Database,
} from 'lucide-react';
import { PHASE1_FILES, type BlueprintFile } from '../data/phase1Data';

function getFileIcon(file: BlueprintFile) {
  if (file.language === 'rules') return Shield;
  if (file.language === 'dart') return Database;
  if (file.language === 'markdown') return FileText;
  return FileCode2;
}

export function Phase1Explorer() {
  const [selectedId, setSelectedId] = useState<string>('settings-screen');
  const [copiedId, setCopiedId] = useState<string | null>(null);

  const selectedFile = useMemo(
    () => PHASE1_FILES.find((f) => f.id === selectedId) ?? PHASE1_FILES[0],
    [selectedId],
  );

  const groupedFolders = useMemo(() => {
    const map = new Map<string, BlueprintFile[]>();
    for (const file of PHASE1_FILES) {
      const existing = map.get(file.folder) ?? [];
      existing.push(file);
      map.set(file.folder, existing);
    }
    return Array.from(map.entries());
  }, []);

  const lines = useMemo(() => selectedFile.content.split('\n'), [selectedFile]);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(selectedFile.content);
      setCopiedId(selectedFile.id);
      window.setTimeout(() => setCopiedId(null), 1800);
    } catch {
      setCopiedId(null);
    }
  };

  const handleDownload = () => {
    const blob = new Blob([selectedFile.content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = selectedFile.name;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  };

  return (
    <section id="files" className="py-16 lg:py-20 bg-[#FFFAF7]">
      <div className="max-w-6xl mx-auto px-6">
        <div className="flex flex-col md:flex-row md:items-end justify-between gap-4 mb-10">
          <div className="max-w-2xl">
            <p className="text-[13px] font-medium text-[#E04D3A] mb-2">
              All 5 Phases Complete · {PHASE1_FILES.length} Complete Files · 100% Offline APK Ready
            </p>
            <h2
              className="font-editorial text-3xl sm:text-4xl font-semibold text-[#141A21] tracking-tight"
              style={{ textWrap: 'balance' }}
            >
              Complete Offline Flutter + Android Kotlin Codebase
            </h2>
            <p className="mt-3 text-[15px] leading-relaxed text-[#5A6270]">
              Runs completely locally inside your Android phone with zero Firebase server
              needed. All files live under <span className="font-mono text-[13px] text-[#141A21]">flutter_blueprint/</span> ready for Git export.
            </p>
          </div>
          <div className="text-[13px] text-[#5A6270] whitespace-nowrap shrink-0 tabular-nums">
            Dart 3.5+ · Drift 2.20 · Firebase Rules v2
          </div>
        </div>

        <div className="soft-card rounded-2xl overflow-hidden border border-[#E7E2DD] grid grid-cols-1 lg:grid-cols-[270px_1fr]">
          {/* Left file tree */}
          <aside className="bg-[#FAF6F3] border-b lg:border-b-0 lg:border-r border-[#E7E2DD] p-4">
            <div className="text-[12px] font-medium text-[#5A6270] px-2 pb-3 border-b border-[#E7E2DD]">
              aftercall_mobile/
            </div>
            <div className="mt-3 space-y-5">
              {groupedFolders.map(([folder, files]) => (
                <div key={folder}>
                  <div className="flex items-center gap-2 px-2 mb-1.5 text-[12px] font-medium text-[#5A6270]">
                    <Folder className="w-3.5 h-3.5 text-[#9CA3AF]" />
                    <span className="truncate">{folder}</span>
                  </div>
                  <div className="space-y-0.5">
                    {files.map((file) => {
                      const Icon = getFileIcon(file);
                      const active = file.id === selectedFile.id;
                      return (
                        <button
                          key={file.id}
                          type="button"
                          onClick={() => setSelectedId(file.id)}
                          className={`w-full flex items-center gap-2.5 px-2.5 py-2 rounded-lg text-left text-[13px] transition-colors cursor-pointer ${
                            active
                              ? 'bg-[#141A21] text-white font-medium'
                              : 'text-[#374151] hover:bg-[#EFEAE5]'
                          }`}
                        >
                          <Icon
                            className={`w-3.5 h-3.5 shrink-0 ${
                              active ? 'text-[#FCA5A5]' : 'text-[#6B7280]'
                            }`}
                          />
                          <span className="truncate font-mono text-[12px]">{file.name}</span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
          </aside>

          {/* Right code viewer */}
          <div className="flex flex-col min-w-0 bg-white">
            {/* File header bar */}
            <div className="flex flex-wrap items-center justify-between gap-3 px-5 py-3.5 border-b border-[#ECEFF4]">
              <div className="min-w-0">
                <p className="font-mono text-[13px] font-semibold text-[#141A21] truncate">
                  {selectedFile.path}
                </p>
                <p className="text-[12px] text-[#5A6270] tabular-nums">
                  {lines.length} lines · {selectedFile.language.toUpperCase()}
                </p>
              </div>
              <div className="flex items-center gap-2 shrink-0">
                <button
                  type="button"
                  onClick={handleCopy}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-[12px] font-medium text-[#141A21] bg-[#F3F4F6] hover:bg-[#E5E7EB] rounded-lg transition-colors cursor-pointer whitespace-nowrap shrink-0"
                >
                  {copiedId === selectedFile.id ? (
                    <>
                      <Check className="w-3.5 h-3.5 text-[#16A34A]" />
                      Copied
                    </>
                  ) : (
                    <>
                      <Copy className="w-3.5 h-3.5" />
                      Copy
                    </>
                  )}
                </button>
                <button
                  type="button"
                  onClick={handleDownload}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-[12px] font-medium text-white bg-[#141A21] hover:bg-[#232C36] rounded-lg transition-colors cursor-pointer whitespace-nowrap shrink-0"
                >
                  <Download className="w-3.5 h-3.5" />
                  Download
                </button>
              </div>
            </div>

            {/* Concise file rationale strip */}
            <div className="px-5 py-3.5 bg-[#F7F9FC] border-b border-[#ECEFF4]">
              <p className="text-[13px] text-[#374151] leading-relaxed">
                {selectedFile.summary}
              </p>
              <div className="mt-2 flex flex-wrap items-center gap-x-4 gap-y-1 text-[12px] text-[#5A6270]">
                {selectedFile.highlights.map((item, idx) => (
                  <span key={item} className="inline-flex items-center gap-2">
                    {idx > 0 && <span aria-hidden="true">·</span>}
                    {item}
                  </span>
                ))}
              </div>
            </div>

            {/* Code viewport */}
            <div className="bg-[#141A21] text-[#E5E7EB] overflow-auto max-h-[520px] code-scroll">
              <table className="w-full border-collapse font-mono text-[12.5px] leading-[1.6]">
                <tbody>
                  {lines.map((line, i) => (
                    <tr key={i} className="hover:bg-white/[0.03]">
                      <td className="select-none text-right pr-4 pl-4 py-0 text-[#64748B] w-[52px] align-top tabular-nums">
                        {i + 1}
                      </td>
                      <td className="pr-5 py-0 whitespace-pre text-[#E2E8F0]">
                        {line || ' '}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
