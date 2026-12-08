# WaitDhikr

> *While the machine thinks, remember.*

**Live Interactive Demo & Downloads:** https://waitdhikr.pages.dev/  
Built from scratch for the **BuildGood Ramadan Global Buildathon** (Dec 7–13, 2026 · Productivity Track).

---

## Why WaitDhikr?
Builders and knowledge workers spend dozens of micro-pauses every day waiting for AI agents (Replit, Claude, ChatGPT) or terminal builds to finish. By reflex, those 15 seconds turn into a tab switch and distraction.

**WaitDhikr** reclaims those quiet pauses into effortless remembrance — with **zero dropdowns, zero streaks, zero guilt, and zero dark patterns.**

## What's Inside
- **`macos/` — Native SwiftUI macOS Menu-Bar App:**
  - Auto-detects **Replit Desktop**, **Claude Desktop**, **ChatGPT Desktop**, and **Cursor** via macOS Accessibility.
  - Zero-lag, event-driven frosted-glass (`NSVisualEffectView`) cursor pill that glides smoothly beside your pointer and fades out when AI finishes.
  - **Contextual Dhikr** by time of day (Morning Barakah, Midday Ease, Pre-Maghrib Istighfar & Salawat, Night Duas).
  - **Quran Ayah of the Day** gently surfaces during long AI waits (20s+) or after extended unbroken work.
  - **20-20-20 Eye & Breath Reset** full-screen frosted sanctuary (`Esc` to exit anytime) + **Mouseclick Whisper** + global `Option+D` hotkey.
- **`extension/` — Chrome / Arc Manifest V3 Extension:**
  - Detects Replit.com, Claude.ai, ChatGPT, and Gemini tabs; bridges to the Mac app on `127.0.0.1:47831` or displays a GPU-accelerated frosted browser fallback.
- **`cli/` — Terminal & Claude Code Hook:**
  - Wrap any slow build (`./cli/waitdhikr npm run build`) or hook Claude Code's `UserPromptSubmit` / `Stop` events.
- **`web/` — Interactive Web Companion (React + TypeScript + Tailwind):**
  - No-install live interactive demo for judges on any OS, plus direct downloads for `WaitDhikr.dmg` and `waitdhikr-extension.zip`.

## Quick Start

### macOS App
```bash
cd macos && ./scripts/build-app.sh && open dist/WaitDhikr.app
```
*(If downloading the unsigned `.dmg` preview: drag to Applications, then run `xattr -cr /Applications/WaitDhikr.app` once or Right-Click → Open.)*

### Web Companion
```bash
cd web && npm install && npm run dev
```

### Terminal Wrapper
```bash
./cli/waitdhikr sleep 5
```

---

*Design for remembrance, not for distraction.*
