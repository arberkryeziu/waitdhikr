// Bridges HTTPS AI tabs (Replit, Claude, ChatGPT, Gemini) to the local macOS WaitDhikr app.
const HOOK_BASE = 'http://127.0.0.1:47831';

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (!message || !message.type) return false;

  if (message.type === 'WAIT_START') {
    const label = encodeURIComponent(message.label || 'AI is thinking');
    fetch(`${HOOK_BASE}/start?label=${label}`)
      .then((res) => sendResponse({ nativeActive: res.ok }))
      .catch(() => sendResponse({ nativeActive: false }));
    return true;
  }

  if (message.type === 'WAIT_STOP') {
    fetch(`${HOOK_BASE}/stop`)
      .then((res) => sendResponse({ nativeActive: res.ok }))
      .catch(() => sendResponse({ nativeActive: false }));
    return true;
  }

  return false;
});
