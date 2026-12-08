(() => {
  const DHIKR = [
    { arabic: 'سُبْحَانَ اللَّهِ', text: 'SubhanAllah' },
    { arabic: 'الْحَمْدُ لِلَّهِ', text: 'Alhamdulillah' },
    { arabic: 'اللَّهُ أَكْبَرُ', text: 'Allahu Akbar' },
    { arabic: 'أَسْتَغْفِرُ اللَّهَ', text: 'Astaghfirullah' },
  ];

  let isWaiting = false;
  let manualOverride = false;
  let dhikrIdx = 0;
  let clickCount = 0;
  let pillEl = null;
  let rotateTimer = null;

  function detectProvider() {
    const host = location.hostname;
    if (host.includes('replit.com')) return 'Replit Agent';
    if (host.includes('claude.ai')) return 'Claude';
    if (host.includes('chatgpt.com') || host.includes('openai.com')) return 'ChatGPT';
    if (host.includes('gemini.google.com')) return 'Gemini';
    return 'AI';
  }

  function isProviderBusy() {
    const host = location.hostname;

    // 1. Replit Agent (first-class support)
    if (host.includes('replit.com')) {
      const stopBtn = document.querySelector(
        'button[aria-label*="Stop" i], button[aria-label*="Cancel" i], button[aria-label*="Pause" i], [data-testid*="stop" i], [data-cy*="stop" i]'
      );
      if (stopBtn && stopBtn.offsetParent !== null) return true;
      const working = document.querySelector(
        '[data-testid*="agent-working" i], [aria-busy="true"][role="status"]'
      );
      if (working && working.offsetParent !== null) return true;
      return false;
    }

    // 2. Claude.ai
    if (host.includes('claude.ai')) {
      const stopBtn = document.querySelector('button[aria-label*="Stop" i]');
      return !!(stopBtn && stopBtn.offsetParent !== null);
    }

    // 3. ChatGPT
    if (host.includes('chatgpt.com') || host.includes('openai.com')) {
      const stopBtn = document.querySelector(
        'button[data-testid="stop-button"], button[aria-label*="Stop" i]'
      );
      return !!(stopBtn && stopBtn.offsetParent !== null);
    }

    // 4. Gemini
    if (host.includes('gemini.google.com')) {
      const stopBtn = document.querySelector(
        'button[aria-label*="Stop" i], .stop-icon'
      );
      return !!(stopBtn && stopBtn.offsetParent !== null);
    }

    return false;
  }

  // Zero-lag GPU-accelerated frosted-blur browser pill (used when native Mac app isn't running)
  function ensurePill() {
    if (pillEl) return pillEl;
    pillEl = document.createElement('div');
    pillEl.id = 'waitdhikr-pill';
    Object.assign(pillEl.style, {
      position: 'fixed',
      top: '0px',
      left: '0px',
      zIndex: '2147483647',
      pointerEvents: 'none',
      display: 'none',
      alignItems: 'center',
      gap: '9px',
      padding: '8px 14px',
      borderRadius: '999px',
      background: 'rgba(18, 20, 24, 0.72)',
      backdropFilter: 'blur(18px) saturate(140%)',
      WebkitBackdropFilter: 'blur(18px) saturate(140%)',
      border: '1px solid rgba(255, 255, 255, 0.14)',
      boxShadow: '0 10px 32px rgba(0, 0, 0, 0.35)',
      color: '#F4EFE6',
      fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
      willChange: 'transform',
      transform: 'translate3d(-999px, -999px, 0)',
    });
    document.documentElement.appendChild(pillEl);
    renderPillContent();
    return pillEl;
  }

  function renderPillContent() {
    if (!pillEl) return;
    const item = DHIKR[dhikrIdx % DHIKR.length];
    const countHtml = clickCount > 0 ? `<span style="opacity:0.55;font-size:11px;">· ${clickCount}</span>` : '';
    pillEl.innerHTML = `
      <span style="width:7px;height:7px;border-radius:999px;background:#E6C98B;box-shadow:0 0 10px rgba(230,201,139,0.7);"></span>
      <span style="font-size:15px;font-weight:600;">${item.arabic}</span>
      <span style="font-size:12px;color:#E6C98B;">${item.text}</span>
      ${countHtml}
    `;
  }

  function showBrowserFallback() {
    const el = ensurePill();
    el.style.display = 'flex';
    renderPillContent();
    clearInterval(rotateTimer);
    rotateTimer = setInterval(() => {
      dhikrIdx = (dhikrIdx + 1) % DHIKR.length;
      renderPillContent();
    }, 5000);
  }

  function hideBrowserFallback() {
    clearInterval(rotateTimer);
    if (pillEl) pillEl.style.display = 'none';
  }

  function setWaiting(next) {
    if (next === isWaiting) return;
    isWaiting = next;
    clickCount = 0;

    if (next) {
      chrome.runtime.sendMessage(
        { type: 'WAIT_START', label: detectProvider() },
        (res) => {
          if (chrome.runtime.lastError || !res || !res.nativeActive) {
            showBrowserFallback();
          } else {
            hideBrowserFallback();
          }
        }
      );
    } else {
      hideBrowserFallback();
      chrome.runtime.sendMessage({ type: 'WAIT_STOP' }, () => {
        void chrome.runtime.lastError;
      });
    }
  }

  // Zero-lag direct GPU transform on pointer move
  window.addEventListener(
    'mousemove',
    (e) => {
      if (!pillEl || pillEl.style.display === 'none') return;
      const x = Math.min(e.clientX + 18, window.innerWidth - 260);
      const y = Math.min(e.clientY + 18, window.innerHeight - 54);
      pillEl.style.transform = `translate3d(${x}px, ${y}px, 0)`;
    },
    { passive: true }
  );

  // Quiet click-to-tasbih when fallback pill is active
  window.addEventListener(
    'click',
    () => {
      if (!isWaiting || !pillEl || pillEl.style.display === 'none') return;
      clickCount += 1;
      dhikrIdx = (dhikrIdx + 1) % DHIKR.length;
      renderPillContent();
    },
    { passive: true }
  );

  // Alt+D manual toggle on any supported tab
  window.addEventListener('keydown', (e) => {
    if (e.altKey && e.key.toLowerCase() === 'd') {
      manualOverride = !manualOverride;
      setWaiting(manualOverride);
    }
  });

  // Debounced DOM observer (low CPU)
  let debounce = null;
  const check = () => {
    if (manualOverride) return;
    setWaiting(isProviderBusy());
  };

  const observer = new MutationObserver(() => {
    clearTimeout(debounce);
    debounce = setTimeout(check, 250);
  });

  observer.observe(document.documentElement, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ['aria-label', 'aria-busy', 'data-testid'],
  });
})();
