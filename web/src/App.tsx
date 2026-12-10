import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Check,
  Chrome,
  Copy,
  Download,
  Eye,
  Laptop,
  Moon,
  Play,
  Square,
  Terminal,
} from 'lucide-react';
import {
  DhikrPhrase,
  WAIT_SCENARIOS,
  WaitScenario,
  getAyahOfTheDay,
  getContextualDhikr,
} from './data/dhikr';

interface FloatingClick {
  id: number;
  x: number;
  y: number;
  phrase: DhikrPhrase;
}

export default function App() {
  const contextual = useMemo(() => getContextualDhikr(), []);
  const ayahOfTheDay = useMemo(() => getAyahOfTheDay(), []);
  const phrases = contextual.phrases;

  const [scenario, setScenario] = useState<WaitScenario>(WAIT_SCENARIOS[0]);
  const [isWaiting, setIsWaiting] = useState(false);
  const [elapsed, setElapsed] = useState(0);
  const [dhikrIndex, setDhikrIndex] = useState(0);
  const [waitClicks, setWaitClicks] = useState(0);
  const [showAyahInPill, setShowAyahInPill] = useState(false);
  const [mouseClickMode, setMouseClickMode] = useState(true);
  const [showEyeReset, setShowEyeReset] = useState(false);
  const [eyeSecondsLeft, setEyeSecondsLeft] = useState(20);
  const [breatheIn, setBreatheIn] = useState(true);
  const [copiedCLI, setCopiedCLI] = useState(false);
  const [copiedSourceBuild, setCopiedSourceBuild] = useState(false);
  const [floatingClicks, setFloatingClicks] = useState<FloatingClick[]>([]);

  const [remembrances, setRemembrances] = useState<number>(() =>
    Number(localStorage.getItem('wd_remembrances') || 18)
  );
  const [reclaimedSeconds, setReclaimedSeconds] = useState<number>(() =>
    Number(localStorage.getItem('wd_reclaimed') || 120)
  );

  // Direct GPU transform ref — zero React re-renders on mousemove
  const pillRef = useRef<HTMLDivElement | null>(null);
  const lastMouse = useRef({ x: 320, y: 240 });
  const clickCounterRef = useRef(0);

  const currentPhrase = phrases[dhikrIndex % phrases.length];

  useEffect(() => {
    localStorage.setItem('wd_remembrances', String(remembrances));
    localStorage.setItem('wd_reclaimed', String(reclaimedSeconds));
  }, [remembrances, reclaimedSeconds]);

  // Zero-lag GPU cursor tracking
  useEffect(() => {
    const positionPill = (x: number, y: number) => {
      if (!pillRef.current) return;
      const maxX = Math.max(window.innerWidth - 320, 12);
      const clampedX = Math.min(Math.max(x + 18, 12), maxX);
      const clampedY = Math.min(Math.max(y + 18, 12), window.innerHeight - 68);
      pillRef.current.style.transform = `translate3d(${clampedX}px, ${clampedY}px, 0)`;
    };

    const onMove = (e: MouseEvent) => {
      lastMouse.current = { x: e.clientX, y: e.clientY };
      if (isWaiting) positionPill(e.clientX, e.clientY);
    };

    if (isWaiting) {
      positionPill(lastMouse.current.x, lastMouse.current.y);
    }

    window.addEventListener('mousemove', onMove, { passive: true });
    return () => window.removeEventListener('mousemove', onMove);
  }, [isWaiting]);

  // Click / Spacebar Tasbih + Mouseclick Whisper
  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      if (showEyeReset) return;
      if (isWaiting) {
        setWaitClicks((c) => c + 1);
        setRemembrances((r) => r + 1);
        setShowAyahInPill(false);
        setDhikrIndex((i) => (i + 1) % phrases.length);
        return;
      }
      if (!mouseClickMode) return;
      clickCounterRef.current += 1;
      if (clickCounterRef.current >= 5) {
        clickCounterRef.current = 0;
        const phrase = phrases[Math.floor(Math.random() * phrases.length)];
        const id = Date.now() + Math.random();
        setRemembrances((r) => r + 1);
        setFloatingClicks((prev) => [...prev.slice(-2), { id, x: e.clientX, y: e.clientY, phrase }]);
        setTimeout(() => {
          setFloatingClicks((prev) => prev.filter((item) => item.id !== id));
        }, 1400);
      }
    };

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && showEyeReset) {
        setShowEyeReset(false);
        return;
      }
      if (e.code === 'Space' && isWaiting && !showEyeReset) {
        const tag = (e.target as HTMLElement)?.tagName;
        if (tag !== 'BUTTON' && tag !== 'INPUT') {
          e.preventDefault();
          setWaitClicks((c) => c + 1);
          setRemembrances((r) => r + 1);
          setShowAyahInPill(false);
          setDhikrIndex((i) => (i + 1) % phrases.length);
        }
      }
    };

    window.addEventListener('click', onClick);
    window.addEventListener('keydown', onKeyDown);
    return () => {
      window.removeEventListener('click', onClick);
      window.removeEventListener('keydown', onKeyDown);
    };
  }, [isWaiting, mouseClickMode, phrases, showEyeReset]);

  // Wait timer — surfaces Ayah of the Day gently at 10s for long waits
  useEffect(() => {
    if (!isWaiting) return;
    const t = window.setInterval(() => {
      setElapsed((prev) => {
        const next = prev + 1;
        if (next === 10) {
          setShowAyahInPill(true);
        } else if (next % 4 === 0 && next < 10) {
          setDhikrIndex((i) => (i + 1) % phrases.length);
        }
        if (next >= scenario.durationSec) {
          setIsWaiting(false);
          setShowAyahInPill(false);
          setReclaimedSeconds((s) => s + scenario.durationSec);
          return scenario.durationSec;
        }
        return next;
      });
    }, 1000);
    return () => clearInterval(t);
  }, [isWaiting, scenario, phrases.length]);

  // Eye & Ayah Reset timer
  useEffect(() => {
    if (!showEyeReset) return;
    const t = window.setInterval(() => {
      setEyeSecondsLeft((s) => {
        if (s <= 1) {
          setShowEyeReset(false);
          setReclaimedSeconds((sec) => sec + 20);
          setRemembrances((r) => r + 1);
          return 20;
        }
        return s - 1;
      });
    }, 1000);
    const b = window.setInterval(() => setBreatheIn((v) => !v), 4000);
    return () => {
      clearInterval(t);
      clearInterval(b);
    };
  }, [showEyeReset]);

  const startWait = (sc: WaitScenario = scenario) => {
    setScenario(sc);
    setElapsed(0);
    setWaitClicks(0);
    setShowAyahInPill(false);
    setIsWaiting(true);
  };

  const stopWait = () => {
    if (!isWaiting) return;
    setIsWaiting(false);
    setShowAyahInPill(false);
    setReclaimedSeconds((s) => s + Math.max(elapsed, 1));
  };

  const formatTime = (sec: number) =>
    sec < 60 ? `${sec}s` : `${Math.floor(sec / 60)}m`;

  const downloadBarakahCard = () => {
    const canvas = document.createElement('canvas');
    canvas.width = 1200;
    canvas.height = 630;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    ctx.fillStyle = '#0D0F12';
    ctx.fillRect(0, 0, 1200, 630);
    ctx.strokeStyle = 'rgba(230, 201, 139, 0.28)';
    ctx.lineWidth = 1.5;
    ctx.strokeRect(48, 48, 1104, 534);

    ctx.fillStyle = '#E6C98B';
    ctx.font = '500 16px sans-serif';
    ctx.fillText('WAITDHIKR', 96, 124);

    ctx.fillStyle = '#F4EFE6';
    ctx.font = '500 58px Georgia, serif';
    ctx.fillText('While the machine thinks,', 96, 250);
    ctx.fillText('remember.', 96, 320);

    ctx.fillStyle = 'rgba(244, 239, 230, 0.65)';
    ctx.font = '400 22px sans-serif';
    ctx.fillText(
      `${remembrances} remembrances · ${formatTime(reclaimedSeconds)} reclaimed from waiting`,
      96,
      430
    );

    const link = document.createElement('a');
    link.download = 'waitdhikr.png';
    link.href = canvas.toDataURL('image/png');
    link.click();
  };

  const visibleLines = Math.min(
    scenario.streamLines.length,
    Math.max(1, Math.ceil((elapsed / scenario.durationSec) * scenario.streamLines.length))
  );

  return (
    <div className="min-h-screen bg-obsidian text-ivory flex flex-col justify-between relative overflow-x-hidden">
      {/* Subtle ambient warmth */}
      <div
        className="pointer-events-none fixed inset-0 opacity-35"
        style={{
          background:
            'radial-gradient(55% 40% at 50% 0%, rgba(230, 201, 139, 0.14) 0%, rgba(13, 15, 18, 0) 70%)',
        }}
      />

      {/* Zero-lag GPU-accelerated frosted-blur cursor pill */}
      <div
        ref={pillRef}
        className={`fixed top-0 left-0 z-50 pointer-events-none hidden sm:flex items-center gap-2.5 px-3.5 py-2 rounded-full bg-[#14171C]/72 backdrop-blur-xl border border-white/15 shadow-[0_12px_36px_rgba(0,0,0,0.45)] will-change-transform transition-opacity duration-200 ${
          isWaiting ? 'opacity-100' : 'opacity-0'
        }`}
        style={{ transform: 'translate3d(-999px, -999px, 0)', maxWidth: 340 }}
      >
        <span className="relative flex w-3.5 h-3.5 items-center justify-center shrink-0">
          <span className="absolute inset-0 rounded-full bg-gold/25 animate-breathe" />
          <span className="w-1.5 h-1.5 rounded-full bg-gold" />
        </span>
        {showAyahInPill ? (
          <div className="min-w-0">
            <p className="font-arabic text-base text-ivory leading-tight truncate">
              {ayahOfTheDay.arabic}
            </p>
            <p className="text-[10.5px] text-gold/90 truncate">
              {ayahOfTheDay.translation} · {ayahOfTheDay.reference}
            </p>
          </div>
        ) : (
          <>
            <span className="font-arabic text-base text-ivory leading-none">
              {currentPhrase.arabic}
            </span>
            <span className="text-xs text-gold/90">{currentPhrase.transliteration}</span>
            {waitClicks > 0 && (
              <span className="text-[11px] text-ivory/50">· {waitClicks}</span>
            )}
          </>
        )}
      </div>

      {/* Frosted-blur Mouseclick Whispers */}
      {floatingClicks.map((fc) => (
        <div
          key={fc.id}
          className="fixed z-40 pointer-events-none animate-float-fade flex items-center gap-2 px-3 py-1 rounded-full bg-[#14171C]/70 backdrop-blur-xl border border-white/15"
          style={{ left: fc.x, top: fc.y - 10 }}
        >
          <span className="font-arabic text-sm text-ivory">{fc.phrase.arabic}</span>
          <span className="text-[11px] text-gold/90">{fc.phrase.transliteration}</span>
        </div>
      ))}

      {/* Full-screen Frosted-Blur Ayah & 20-20-20 Eye Reset */}
      {showEyeReset && (
        <div className="fixed inset-0 z-50 bg-[#0A0C0F]/68 backdrop-blur-2xl flex flex-col items-center justify-between py-12 px-6 text-center">
          <div />

          <div className="flex flex-col items-center gap-9 max-w-xl">
            {/* Standalone breathing halo above the verse — never collides with text */}
            <div className="relative flex items-center justify-center w-28 h-28">
              <div
                className="absolute inset-0 rounded-full border border-gold/25 transition-transform duration-[4000ms] ease-in-out"
                style={{ transform: breatheIn ? 'scale(1.18)' : 'scale(0.86)' }}
              />
              <div
                className="absolute inset-3 rounded-full bg-gold/10 transition-transform duration-[4000ms] ease-in-out"
                style={{ transform: breatheIn ? 'scale(1.14)' : 'scale(0.82)' }}
              />
              <span className="w-2 h-2 rounded-full bg-gold/90" />
            </div>

            <div className="space-y-3.5 px-4">
              <p className="font-arabic text-3xl sm:text-4xl text-ivory leading-relaxed">
                {ayahOfTheDay.arabic}
              </p>
              <p className="text-sm sm:text-base text-gold leading-relaxed max-w-lg mx-auto">
                {ayahOfTheDay.translation}
              </p>
              <p className="text-xs text-ivory/45">{ayahOfTheDay.reference}</p>
            </div>

            <div className="space-y-1.5 pt-2">
              <p className="text-sm text-ivory/85">Look 6 meters away · Breathe</p>
              <p className="text-xs font-mono text-ivory/45">{eyeSecondsLeft}s</p>
            </div>
          </div>

          <button
            onClick={() => setShowEyeReset(false)}
            className="text-[11px] text-ivory/50 hover:text-ivory/85 px-3 py-1 rounded-full border border-white/15 transition"
          >
            Esc
          </button>
        </div>
      )}

      {/* Minimal Header */}
      <header className="relative z-10 max-w-3xl w-full mx-auto px-6 pt-8 flex items-center justify-between">
        <div className="flex items-center gap-2 text-sm font-medium text-ivory/90">
          <Moon className="w-4 h-4 text-gold" />
          <span>WaitDhikr</span>
        </div>
        <div className="text-xs font-mono text-ivory/45">
          {remembrances} remembrances · {formatTime(reclaimedSeconds)} reclaimed
        </div>
      </header>

      {/* Main Content */}
      <main className="relative z-10 max-w-3xl w-full mx-auto px-6 py-12 space-y-14">
        {/* Hero */}
        <section className="text-center space-y-3 max-w-xl mx-auto">
          <h1 className="font-serif text-4xl sm:text-5xl font-medium tracking-tight text-ivory">
            While the machine thinks, remember.
          </h1>
          <p className="text-sm text-ivory/55 leading-relaxed">
            A quiet macOS companion &amp; browser bridge that turns AI and build waiting time into
            contextual Dhikr, breathing, and an Ayah of the Day.
          </p>
        </section>

        {/* LAYER 1: Clearly Badged Interactive Browser Demo */}
        <section className="rounded-3xl bg-sanctuary/70 backdrop-blur-xl border border-white/10 p-6 space-y-5 shadow-2xl">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-2">
              <span className="text-[11px] uppercase tracking-[0.16em] px-2.5 py-1 rounded-full bg-gold/12 text-gold border border-gold/25">
                Interactive Demo · No Install Needed
              </span>
            </div>
            <span className="text-[11px] text-ivory/45">{contextual.periodLabel}</span>
          </div>

          {/* Provider selector (Replit first) */}
          <div className="flex flex-wrap gap-1.5">
            {WAIT_SCENARIOS.map((sc) => (
              <button
                key={sc.id}
                onClick={() => {
                  setScenario(sc);
                  if (isWaiting) startWait(sc);
                }}
                className={`text-xs px-3 py-1.5 rounded-full transition ${
                  scenario.id === sc.id
                    ? 'bg-ivory/12 text-ivory border border-gold/40'
                    : 'text-ivory/50 hover:text-ivory/80 border border-transparent'
                }`}
              >
                {sc.label}
              </button>
            ))}
          </div>

          {/* Quiet Simulator */}
          <div className="rounded-2xl bg-obsidian/80 border border-white/8 p-5 space-y-4">
            <div className="flex items-center justify-between gap-4">
              <div className="flex items-center gap-2 text-xs font-mono text-ivory/65 truncate">
                <span
                  className={`w-1.5 h-1.5 rounded-full ${
                    isWaiting ? 'bg-gold animate-pulse' : 'bg-sage/70'
                  }`}
                />
                <span className="truncate">{scenario.prompt}</span>
              </div>

              {!isWaiting ? (
                <button
                  onClick={() => startWait(scenario)}
                  className="shrink-0 px-4 py-1.5 rounded-full bg-gold text-obsidian text-xs font-medium hover:bg-gold/90 flex items-center gap-1.5 transition"
                >
                  <Play className="w-3 h-3 fill-current" />
                  Try Wait Pill
                </button>
              ) : (
                <button
                  onClick={stopWait}
                  className="shrink-0 px-4 py-1.5 rounded-full bg-white/10 text-ivory text-xs hover:bg-white/15 flex items-center gap-1.5 transition"
                >
                  <Square className="w-2.5 h-2.5 fill-current" />
                  {scenario.durationSec - elapsed}s
                </button>
              )}
            </div>

            <div className="min-h-[82px] font-mono text-xs text-ivory/60 space-y-1.5">
              {!isWaiting && elapsed === 0 ? (
                <p className="text-ivory/35">
                  Press &ldquo;Try Wait Pill&rdquo;, move your cursor, and click or tap Space for
                  quiet Tasbih. After 10s, today&apos;s Ayah appears automatically.
                </p>
              ) : (
                scenario.streamLines.slice(0, visibleLines).map((line, i) => (
                  <p key={i} className={i === visibleLines - 1 && isWaiting ? 'text-gold/90' : ''}>
                    {line}
                  </p>
                ))
              )}
            </div>
          </div>

          {/* Minimal Action Strip */}
          <div className="flex flex-wrap items-center justify-between gap-4 text-xs text-ivory/55 pt-1">
            <label className="flex items-center gap-2 cursor-pointer hover:text-ivory/80 transition">
              <input
                type="checkbox"
                checked={mouseClickMode}
                onChange={(e) => setMouseClickMode(e.target.checked)}
                className="accent-[#E6C98B]"
              />
              <span>Mouseclick whisper</span>
            </label>

            <div className="flex items-center gap-5">
              <button
                onClick={() => {
                  setEyeSecondsLeft(20);
                  setShowEyeReset(true);
                }}
                className="hover:text-ivory transition flex items-center gap-1.5"
              >
                <Eye className="w-3.5 h-3.5 text-sage" />
                Ayah &amp; 20s Reset
              </button>
              <button
                onClick={downloadBarakahCard}
                className="hover:text-ivory transition flex items-center gap-1.5"
              >
                <Download className="w-3.5 h-3.5 text-gold" />
                Barakah Card
              </button>
            </div>
          </div>
        </section>

        {/* LAYER 2: Install the Real Product */}
        <section className="space-y-4">
          <div className="flex items-baseline justify-between">
            <h2 className="font-serif text-2xl text-ivory">Use the real app on your machine</h2>
            <span className="text-xs text-ivory/40">Free · Open · Local-first</span>
          </div>

          <div className="grid sm:grid-cols-3 gap-4">
            <div className="rounded-2xl bg-sanctuary/60 border border-white/10 p-5 flex flex-col justify-between gap-4">
              <div className="space-y-2">
                <Laptop className="w-4 h-4 text-gold" />
                <p className="text-sm font-medium text-ivory">macOS Menu-Bar App</p>
                <p className="text-xs text-ivory/55 leading-relaxed">
                  Native SwiftUI frosted-glass pill. Auto-detects Replit Desktop, Claude Desktop,
                  ChatGPT &amp; Cursor system-wide.
                </p>
              </div>
              <div className="space-y-2">
                <a
                  href="/WaitDhikr.dmg"
                  download
                  className="inline-flex items-center gap-1.5 text-xs text-gold hover:underline"
                >
                  <Download className="w-3.5 h-3.5" />
                  Download macOS App (.dmg)
                </a>
                <p className="text-[10.5px] text-ivory/40 leading-relaxed">
                  Unsigned hackathon preview: drag to Applications, then run{' '}
                  <code className="text-ivory/60">xattr -cr /Applications/WaitDhikr.app</code> or
                  Right-Click → Open.
                </p>
                <p className="text-[10px] font-mono text-ivory/30 truncate" title="22b269d04c5583b0317cb75a54c819cdbc465ce1cec885feceec606c3f1c87df">
                  SHA-256: 22b269d04c55…c3f1c87df
                </p>
              </div>
            </div>

            <div className="rounded-2xl bg-sanctuary/60 border border-white/10 p-5 flex flex-col justify-between gap-4">
              <div className="space-y-2">
                <Chrome className="w-4 h-4 text-sage" />
                <p className="text-sm font-medium text-ivory">Chrome / Arc Extension</p>
                <p className="text-xs text-ivory/55 leading-relaxed">
                  Detects Replit.com, Claude.ai, ChatGPT &amp; Gemini tabs — bridges to the Mac app
                  or runs a frosted browser fallback.
                </p>
              </div>
              <a
                href="/waitdhikr-extension.zip"
                download
                className="inline-flex items-center gap-1.5 text-xs text-gold hover:underline"
              >
                <Download className="w-3.5 h-3.5" />
                Download Extension (.zip)
              </a>
            </div>

            <div className="rounded-2xl bg-sanctuary/60 border border-white/10 p-5 flex flex-col justify-between gap-4">
              <div className="space-y-2">
                <Terminal className="w-4 h-4 text-ivory/80" />
                <p className="text-sm font-medium text-ivory">Terminal &amp; Claude Hook</p>
                <p className="text-xs text-ivory/55 leading-relaxed">
                  Wrap any slow build or hook Claude Code so WaitDhikr appears whenever your
                  terminal thinks.
                </p>
              </div>
              <button
                onClick={() => {
                  navigator.clipboard?.writeText('./cli/waitdhikr npm run build');
                  setCopiedCLI(true);
                  setTimeout(() => setCopiedCLI(false), 1800);
                }}
                className="inline-flex items-center gap-1.5 text-xs text-gold hover:underline text-left"
              >
                {copiedCLI ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
                {copiedCLI ? 'Copied CLI command' : 'Copy CLI wrapper'}
              </button>
            </div>
          </div>

          {/* Calm Transparency & Trust Strip (for judges & unsigned .dmg confidence) */}
          <div className="rounded-2xl bg-sanctuary/40 border border-white/8 px-5 py-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs text-ivory/55">
            <div className="space-y-1">
              <p className="text-ivory/80 font-medium">
                100% Open Source · 0 Network Calls · 0 Telemetry
              </p>
              <p className="text-[11px] text-ivory/45 leading-relaxed">
                Accessibility is used strictly locally to detect AI Stop buttons &amp; quiet clicks.
                Inspect every Swift file on{' '}
                <a
                  href="https://github.com/arberkryeziu/waitdhikr"
                  target="_blank"
                  rel="noreferrer"
                  className="text-gold hover:underline"
                >
                  GitHub
                </a>{' '}
                or compile from source in 4 seconds with zero Gatekeeper prompt.
              </p>
            </div>
            <button
              onClick={() => {
                navigator.clipboard?.writeText(
                  'git clone https://github.com/arberkryeziu/waitdhikr.git && cd waitdhikr/macos && ./scripts/build-app.sh && open dist/WaitDhikr.app'
                );
                setCopiedSourceBuild(true);
                setTimeout(() => setCopiedSourceBuild(false), 2000);
              }}
              className="shrink-0 inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-white/8 hover:bg-white/12 text-ivory/80 text-[11px] transition"
            >
              {copiedSourceBuild ? <Check className="w-3.5 h-3.5 text-sage" /> : <Copy className="w-3.5 h-3.5 text-gold" />}
              {copiedSourceBuild ? 'Copied build command' : 'Build from source (4s)'}
            </button>
          </div>
        </section>
      </main>

      <footer className="relative z-10 text-center text-[11px] text-ivory/35 pb-8">
        Design for remembrance, not for distraction · BuildGood Ramadan Global Buildathon
      </footer>
    </div>
  );
}
