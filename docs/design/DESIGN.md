---
name: Private Ambient Intelligence
colors:
  surface: '#faf8ff'
  surface-dim: '#d2d9f4'
  surface-bright: '#faf8ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f2f3ff'
  surface-container: '#eaedff'
  surface-container-high: '#e2e7ff'
  surface-container-highest: '#dae2fd'
  on-surface: '#131b2e'
  on-surface-variant: '#434655'
  inverse-surface: '#283044'
  inverse-on-surface: '#eef0ff'
  outline: '#737686'
  outline-variant: '#c3c6d7'
  surface-tint: '#0053db'
  primary: '#004ac6'
  on-primary: '#ffffff'
  primary-container: '#2563eb'
  on-primary-container: '#eeefff'
  inverse-primary: '#b4c5ff'
  secondary: '#6b38d4'
  on-secondary: '#ffffff'
  secondary-container: '#8455ef'
  on-secondary-container: '#fffbff'
  tertiary: '#006242'
  on-tertiary: '#ffffff'
  tertiary-container: '#007d55'
  on-tertiary-container: '#bdffdb'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dbe1ff'
  primary-fixed-dim: '#b4c5ff'
  on-primary-fixed: '#00174b'
  on-primary-fixed-variant: '#003ea8'
  secondary-fixed: '#e9ddff'
  secondary-fixed-dim: '#d0bcff'
  on-secondary-fixed: '#23005c'
  on-secondary-fixed-variant: '#5516be'
  tertiary-fixed: '#6ffbbe'
  tertiary-fixed-dim: '#4edea3'
  on-tertiary-fixed: '#002113'
  on-tertiary-fixed-variant: '#005236'
  background: '#faf8ff'
  on-background: '#131b2e'
  surface-variant: '#dae2fd'
typography:
  display-lg:
    fontFamily: Inter
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
    letterSpacing: -0.025em
  headline-lg:
    fontFamily: Inter
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Inter
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
    letterSpacing: -0.015em
  headline-sm:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: -0.01em
  body-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
    letterSpacing: -0.005em
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
    letterSpacing: 0em
  body-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
    letterSpacing: 0em
  label-lg:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Inter
    fontSize: 10px
    fontWeight: '700'
    lineHeight: 12px
    letterSpacing: 0.05em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-sm: 0.75rem
  gutter-lg: 1.5rem
  margin: 1rem
  margin-sm: 0.75rem
  margin-lg: 1.5rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

> **Canonical-source note**: the per-screen mockups (`docs/design/old/<screen>/code.html`)
> are the canonical visual reference. Where this document's prose (e.g. the `rounded`
> frontmatter scale: xl = 1.5 rem/24 px, or component specs like the 20 px meeting
> card) disagrees with a mockup, **the mockup wins** — mockups use Tailwind's
> default radius scale (`rounded-lg` 8 px, `rounded-xl` 12 px, `rounded-2xl` 16 px).
> The color and typography token values in this frontmatter ARE canonical.

## Brand & Style

This design system is engineered for zero-trust, completely on-device acoustic intelligence. The core personality rests on three pillars: absolute cryptographic assurance, ambient utility, and editorial clarity. The interface must communicate rigorous local execution without feeling cold, intimidating, or purely cryptographic. It achieves this by balancing technical transparency with serene, frictionless productivity.

The visual style blends **Modern High-Integrity Utility** with **Soft Layered Tactility**. High-contrast typography provides instant readability in fast-moving meeting environments, while generous corner radiuses and subtle, cool-toned elevations eliminate mechanical stiffness. Visual indicators explicitly celebrate local data boundaries: offline states are celebrated as active safeguards rather than missing connectivity. Surfaces remain clean, calm, and distraction-free to maintain focus during live recordings.

## Colors

The palette establishes a clear tripartite functional role:
- **Primary Core (`#2563EB`)**: Drives system authority, recording triggers, primary navigation, and high-priority interactions. Paired with `#EFF6FF` for resting card surfaces, hover states, and structural selection fills.
- **Intelligence Lilac (`#8B5CF6`)**: Reserved exclusively for AI operations—such as live transcription generation, summarization tokens, speaker diarization tags, and action item detection. Paired with `#F5F3FF` for contextual AI insight backdrops.
- **Air-Gapped Shield Green (`#10B981`)**: Dedicated to privacy verification, on-device encryption indicators, hardware microphone activity status, and completion states. Supported by `#ECFDF5` for persistent privacy assurance banners.
- **Neutral Structure (`#0F172A`, `#64748B`, `#E2E8F0`)**: Grounds the layout. `#F8FAFC` forms the muted ambient canvas, while `#FFFFFF` provides clean separation on interactive cards and modal surfaces.

Avoid saturated gradients for AI representations; keep background fills pastel and text labels high-contrast (`#0F172A` or `#64748B`) to guarantee AA/AAA compliance across all screen contexts.

## Typography

The typography relies on Inter for its neutral, highly legible grotesk rhythm and optimized micro-features at small reading scales.

- **Headlines**: Use negative tracking (`-0.015em` to `-0.025em`) with semi-bold to bold weights to anchor visual priority quickly in mobile formats.
- **Body & Transcripts**: Body text prioritizes comfortable reading during extended transcript scanning. Paragraph spacing is generous, and line-heights are fixed at 1.4x to 1.5x the font size.
- **Timestamps, Indicators & Meta**: Rendered in `label-sm` and `label-md` with slight positive tracking (`0.02em` to `0.05em`) to ensure legibility when set alongside icons or inside tight chips. Use tabular numbers (`font-variant-numeric: tabular-nums`) across all timestamps and duration indicators to eliminate layout shifts during active recording.

## Layout & Spacing

The layout is built around a mobile-first single-column structure that expands into a 2-column split (Audio Transcript vs. Dynamic Insights/Notes) on tablets or wider landscape screens.

- **Margins & Safe Zones**: Native mobile screens enforce a `1rem` (16px) horizontal outer margin, scaling up to `1.5rem` (24px) on tablet viewports. Pinned bottom floating panels account for safe area insets plus an additional `0.75rem` vertical buffer.
- **Rhythm**: Spacing follows a strict 4px/8px modular scale. Tight micro-gaps (`space-xs` to `space-sm`) connect related text pairs, such as speaker names and timestamps. Section separations and structural groupings use `space-lg` to `space-xl`.
- **Vertical Hierarchy**: Live meeting summaries place transcript entries inside stacked cards with `space-sm` gaps, ensuring high data density without overlapping touches.

## Elevation & Depth

Visual depth is communicated primarily through distinct surface tiers and subtle, cool-tinted ambient shadows, avoiding heavy drops that distract from text legibility:

- **Level 0 (Base Canvas)**: `#F8FAFC`. Completely flat with zero shadow.
- **Level 1 (Card & Content Container)**: `#FFFFFF` resting on `#F8FAFC`, framed by a fine border (`1px solid #E2E8F0`) and paired with `shadow-sm` (`0 1px 3px 0 rgba(15, 23, 42, 0.05), 0 1px 2px -1px rgba(15, 23, 42, 0.05)`).
- **Level 2 (Interactive Floating Elements & Floating Mic Island)**: `#FFFFFF` elevated with `shadow-md` (`0 4px 6px -1px rgba(15, 23, 42, 0.07), 0 2px 4px -2px rgba(15, 23, 42, 0.05)`).
- **Level 3 (Modals, Overlays, and Drawer Sheets)**: Elevated with `shadow-lg` (`0 10px 15px -3px rgba(15, 23, 42, 0.08), 0 4px 6px -4px rgba(15, 23, 42, 0.04)`), layered atop a darkened backdrop with `rgba(15, 23, 42, 0.4)` and a 4px blur filter.

Tinted borders accompany context states: AI-focused cards feature a subtle `1px solid rgba(139, 92, 246, 0.25)` rim, while active verified offline containers feature a `1px solid rgba(16, 185, 129, 0.3)` border.

## Shapes

The design uses an approachable, fluid shape language centered on roundedness tier `2`:
- **Cards & Primary Modules**: Feature standard `1rem` (16px) or prominent `1.5rem` (24px) corner radii (`rounded-xl` to `rounded-2xl`). This softens data-heavy screens and distinguishes the app from traditional spreadsheets or linear text editors.
- **Controls & Input Fields**: Buttons and text inputs use a uniform `0.75rem` (12px) to `1rem` (16px) radius for comfortable tap feedback.
- **Privacy Badges, Status Chips & Dynamic Action Buttons**: Rendered as fully rounded pills (`border-radius: 9999px`) to immediately convey their interactive or non-structural tag status.

## Components

### Buttons
- **Primary**: Solid `#2563EB` background with `#FFFFFF` text. Height: 48px on mobile for generous touch targeting. Rounded-xl (12px). Active state transitions to `#1D4ED8`.
- **Secondary / AI Action**: Background `#F5F3FF`, text `#8B5CF6`, border `1px solid rgba(139, 92, 246, 0.2)`. Used for "Generate Summary", "Extract Action Items", and "Regenerate".
- **Recording Bar Primary**: High-visibility pill button with dynamic waveform visualizers and direct pause/stop controls.

### Privacy Badges & Chips
- **Offline Assurance Pill**: Always visible during active capture. Built with `#ECFDF5` container, `#10B981` text, a 14px lock icon, and a pulsing status dot. Pill-shaped (`rounded-full`), padded `space-xs` vertically and `space-sm` horizontally.
- **AI Highlight Chips**: Lilac container `#F5F3FF`, `#8B5CF6` typography, applied to key phrases, identified decisions, and action items.

### Cards
- **Meeting Session Card**: Surface `#FFFFFF`, border `1px solid #E2E8F0`, `border-radius: 20px`, internal padding `space-md` (16px). Features metadata rows (date, duration, offline-verified status) in `body-sm` neutral `#64748B`.
- **AI Summary Card**: Surface `#F5F3FF`, border `1px solid rgba(139, 92, 246, 0.15)`, radius 20px. Emphasizes synthesized bullets with bold lead-in tags.

### Lists & Live Transcripts
- Speaker items alternate with subtle visual groupings. Left border indicator displays assigned speaker color. Text size defaults to `body-md` with `line-height: 22px`. Timestamps sit right-aligned in `label-sm` with `#64748B`.

### Form Fields & Inputs
- Background `#FFFFFF`, border `1px solid #E2E8F0`, padding `0.75rem 1rem`. Focus state features a crisp double ring: `border-color: #2563EB`, with a soft glow `box-shadow: 0 0 0 3px rgba(37, 99, 235, 0.15)`.

### Audio Waveform / Live Visualizer
- Minimalist vertical bar meter tinted with `#2563EB` (speech) transitioning to `#8B5CF6` when local model processing is actively processing chunks. Bars use pill geometry (width 3px, gap 2px).