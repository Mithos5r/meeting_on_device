# UI/UX Specification — Local AI Meeting Assistant (meeting_on_device)

> **Canonical visual source**: the mockup in each `docs/design/old/<screen>/` folder
> (`code.html` + `screen.png`) and the token spec in `docs/design/DESIGN.md`.
> This document is a textual companion only — **when prose and mockups disagree,
> the mockups win**. A mockup element that is only an empty placeholder (e.g. an
> HTML comment) is intentionally unspecified and must not be invented.
>
> Iconography: mockups use Google *Material Symbols Outlined* (some with FILL 1).
> Flutter's `Icons` class has no FILL variants — implementations use the standard
> Material outlined equivalents (e.g. `Icons.shield_outlined`, `Icons.lock_outline`,
> `Icons.check_circle`). Do not invent icons.

## 0. Decisions log

- **No live transcript preview during recording.** Transcription runs strictly
  after the user taps "Stop & Process" (batch: 30 s chunks with 5 s overlap).
  The `active_recording` mockup contains only an empty placeholder for a live
  transcript stream — nothing is to be built there, ever.
- **Speaker diarization is LLM-assisted** — part of the local LLM pipeline
  (overlap removal + speaker attribution + minutes). It is **not** a separately
  downloadable module; the download screen lists exactly two models: Whisper STT
  and the local LLM.
- **Transcription output language**: Whisper's selectable codes (`en`, `es`, …).
  "Auto" is not detection — it falls back to Whisper's default, which transcribes
  into English. The user picks the language on the recording screen.
- Empty design folder `private_ambient_intelligence/` was removed; the design
  system is `DESIGN.md` + the component kit mockup.

## 1. Design System & Style Guide

### Color Palette
Material-3-style tokens defined in `DESIGN.md` (canonical). Key ones:

- Primary `#004AC6` (actions, active states) / primary-container `#2563EB`
- Secondary (Intelligence Lilac) `#6B38D4` / secondary-container `#8455EF` /
  secondary-fixed `#E9DDFF`
- Tertiary (Air-Gapped Green) `#006242` / tertiary-container `#007D55` /
  tertiary-fixed `#6FFBBE`
- Surfaces: background `#FAF8FF`, container tiers `#F2F3FF` / `#EAEDFF` /
  `#E2E7FF` / `#DAE2FD`, cards `#FFFFFF`
- Text: on-surface `#131B2E`, on-surface-variant `#434655`, outline `#737686`

### Style Principles
- Minimalist, high readability, prominent status feedback.
- Radii per mockups: `rounded` 4, `md` 6, `lg` 8, `xl` **12**, `2xl` 16, pills
  fully rounded. (24 px appears nowhere in the mockups.)
- Subtle `shadow-sm` on cards/pills; no borders unless the mockup shows one.
- Type: Inter (bundled), tiers from `DESIGN.md` (display/headline/body/label).

---

## 2. Reusable UI Components
(Visual reference: `ui_component_kit_design_catalog/code.html`.)

1. **AppButton**: Primary (`#2563EB` bg, white text, 48 px, radius 12, label-lg,
   optional icon), Secondary (`#F2F3FF` bg / `#8455EF` fg), Success
   (`#007D55`), loading keeps the label beside the spinner, disabled
   `#EAEDFF` bg / `#434655` fg.
2. **PrivacyBadge**: pill, lock icon, variants — default `#007D55` bg /
   `#BDFFDB` text, plus "Air-Gapped" and "Active Monitor" (pulsing dot) forms.
3. **ModelDownloadCard**: 36 px icon box (mic→STT / psychology→LLM), label-lg
   title + body-sm subtitle, pill status chip (Ready `#007D55`@20% /
   Downloading `#E9DDFF` / Queued `#E2E7FF`), 6 px progress bar in every state
   (ready = full `#006242`), footer with size + "Cached Locally" / speed.
4. **AudioWaveformWidget**: 32 pill bars, 6 px wide / 4 px gap, ~80 px tall,
   discrete colors `#2563EB` / `#8455EF` / `#004AC6` / `#6B38D4`, jitter every
   160 ms while recording, collapse to ~15 % height when paused. Mini
   spark-line variant for meeting cards.
5. **ProcessingStepTile**: card per step (not a connected timeline): indicator —
   completed `#6FFBBE` bg + filled check `#005236`; in-progress `#8455EF` bg +
   white spinner; pending `schedule` icon `#737686` on `#E2E7FF`; right status
   chip ("Done • 1.2 s" / "Processing 68%" / "Queued").
6. **MeetingCard**: date pill + title (2-line clamp) + model tag chips +
   "Local Synthesis" preview box + action-items pill (real count) + mini
   waveform + chevron.
7. **ChatBubble**: user — solid `#004AC6`, white text, radius 16 with small
   tail, timestamp white@75 %; AI — white bg, `#131B2E` text, "Local LLM"
   header (auto_awesome + response-time chip) and optional source footer.

---

## 3. Application Screen Specifications

### Screen 1: Model Download Check (DownloadCheckScreen)
- Emblem: 80 px circle on `#E2E7FF` with radial gradient + `verified_user`
  corner badge (tertiary bg, white icon); pill "Local AI Engine Setup".
- Title "Setting up local AI" + subtitle (320 px max width).
- **Overall progress**: downloading icon + MB-weighted label
  ("179 MB / 280 MB (64 %)"), 10 px gradient bar `#004AC6→#8455EF`,
  footer "Local NVMe Encrypted Storage".
- Section label "Acoustic & Intelligence Modules"; two ModelDownloadCards
  (Whisper STT ≈151 MB, local LLM ≈2.59 GB). No third card (see decisions).
- **Storage & Performance Profile** box: required storage (real sizes),
  device-chipset speed note.
- Bottom-pinned CTA "Continue to App" (arrow_forward icon) — enabled when both
  required models are Ready; helper text + privacy pill below.

### Screen 2: Privacy & Onboarding (PrivacyInfoScreen)
- Hero card: shield logo in white circle + "Local" lock orbit badge
  (tertiary-container), soft lilac/green blurred auras, "Cryptographically
  Sandboxed" pill, title "Your Privacy is Absolute" + subtitle.
- **Three** guarantee cards: Zero Data Leaves Device / Airplane-Mode Ready /
  On-Device NPU Processing (solid pastel icon chips, distinct icon colors).
- Hardware Speed Notice (label-md) + "Strict Local Isolation" row with
  "Enforced" pill; "Get Started" CTA; offline badge.

### Screen 3: Home / Meetings Dashboard (HomeScreen)
- Header: brand tile + two-line title + offline pill (pulsing dot, tertiary).
- Offline banner ("100% Offline Mode Active" / "Neural Engine (NPU) Running •
  0 KB Sent"), search field (outline-colored hint) + 32×32 `graphic_eq`
  audio-filter button.
- Functional filter chips: All / Action items / English / Spanish (active
  `#004AC6` bg white text, inactive `#EAEDFF`, borderless) — they filter the
  list live; search filters by text.
- MeetingCards (see component). Empty state when no meetings.
- **FAB**: extended pill "New Recording" — `#004AC6`, mic in inner
  `onPrimary@20 %` circle, pulsing glow halo, centered above the tab bar.
- **Bottom tab bar**: Meetings / Record (center 44 px `#004AC6` circle, `add`)
  / Models / Settings.

### Screen 4: Active Recording (RecordingScreen)
- Wakelock enforced while active.
- Keep-awake banner: pulsing dot + "Screen lock disabled • Local audio buffer
  active" + "Protected" (shield, tertiary).
- Session title row: editable title (28 px edit button) + **language pill**
  (translate icon + "EN (Whisper Auto)" + expand_more → picker sheet; 'auto'
  maps to Whisper's English default).
- Timer: display-lg tabular "REC TIME" + RECORDING badge (error-container,
  pulsing dot).
- Waveform card: `graphic_eq` header + "−18 dB • Good Clarity" chip; 32-bar
  waveform (component); footer "LiteRT 4-bit Engine" / "Zero Cloud Packets".
- **No live transcript preview** (see decisions).
- Controls panel: **Note** button (star, pins timestamp → 4 s toast
  "Timestamp pinned at HH:MM:SS" with Dismiss); Pause/Resume lilac
  (`#E9DDFF` bg / `#23005C` text, pause/play_circle icons); "Stop & Process"
  blue (`auto_awesome` + stop icons), wider than Pause (flex 1 : 1.4).

### Screen 5: AI Processing Pipeline (ProcessingScreen)
- Hero card on `#F2F3FF`: "Active NPU Synthesis" pill (tertiary-fixed),
  "Step X of 4" (real value), headline-md "Processing Meeting Locally",
  subtitle "Please keep the app open while local neural engines execute
  inference.", meeting metadata pill (title + duration + size), ambient glows.
- Overall progress: label + real % , 8 px gradient bar `#004AC6→#6B38D4`.
- "PIPELINE STAGES" label; **four separate step cards** (white, radius 12,
  shadow-sm, 8 px gaps — no connector lines): 1. Audio Segmentation →
  2. Whisper STT Transcription → 3. Speaker Diarization & Overlap Removal →
  4. Local LLM Executive Synthesis, each with its status chip.
- Buttons: "Run in background (limited by OS)" (`#E2E7FF` / primary) and
  "Cancel Processing" (error text, confirm dialog, aborts + navigates back).
- No bottom assurance banner (privacy copy lives in the hero).

### Screen 6: Meeting Details & Q&A (MeetingDetailScreen)
- No title AppBar — scroll body: back-only app bar; "On-Device Processed" pill
  (`#E9DDFF` / `#23005C`), headline-md title, metadata row (calendar, timer,
  language — real data), three export pills: **Export Markdown / Share Text /
  Export Audio**.
- **Segmented tabs** (track `#E2E7FF` radius 16; active segment white radius 12
  with icon): "Summary & Minutes" (summarize) / "Ask AI (Local Q&A)"
  (smart_toy).
- Summary tab — white cards (radius 16, shadow-sm, 4 px gradient accent strip,
  32 px icon-box header):
  - **Key Takeaways** ("High Confidence" chip; summary paragraph + takeaway
    rows on `#F2F3FF` with primary dot markers — real data).
  - **Action Items** (checklist: real counter "X of Y Complete", tappable
    checkbox that persists, assignee-bold task text — real data).
  - **Speaker Breakdown** (talk-time ratio bar `#004AC6`/`#6B38D4` computed
    from speaker segments, legend, participant rows with initial avatars).
- Q&A tab: "Local Vector Search Active" callout; ChatBubble components (user
  solid `#004AC6`; AI white with "Local LLM" header + source footer); input
  bar (mic placeholder button, borderless field, `#004AC6` send) — send appends
  the user bubble and streams the local LLM answer.
