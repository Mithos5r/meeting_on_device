# UI/UX Specification for Stitch: Local AI Meeting Assistant

## 1. Design System & Style Guide

### Color Palette
- Primary Blue: #2563EB (Main actions, active states, key accents)
- Secondary Lilac / Soft Purple: #8B5CF6 (AI processing indicators, smart highlights)
- Accent Green: #10B981 (Success states, privacy badges, completed steps)
- Background White / Off-White: #F8FAFC (Clean light background)
- Surface White: #FFFFFF (Cards, modals, sheet backgrounds)
- Text Primary: #0F172A (High contrast reading)
- Text Secondary: #64748B (Subtitles, metadata)

### Typography & Style Principles
- Modern, minimalist, highly readable, clean aesthetic.
- Subtle drop shadows, rounded corners (BorderRadius of 16 or 24).
- Clear visual hierarchy with prominent status feedback.

---

## 2. Reusable UI Components

Please generate modular, self-contained Flutter UI components for the following design elements:

1. **AppButton**: Primary (Blue), Secondary (Lilac outlined), and Success (Green) button variants with loading indicator states.
2. **PrivacyBadge**: Compact pill-shaped chip in green/white featuring a lock icon and text "100% Offline & Private".
3. **ModelDownloadCard**: Card widget showing AI model download status (Whisper / LiteRT-LM), progress bar, size (e.g., "39 MB / 140 MB"), and status icon (Pending / Downloading / Ready).
4. **AudioWaveformWidget**: Animated widget using CustomPainter to create a smooth frequency wave effect (blue/lilac gradients) for active recording visual feedback.
5. **ProcessingStepTile**: Vertical timeline step component showing current AI pipeline progress (Pending, In-Progress with spinner, Completed with green checkmark).
6. **MeetingCard**: List item card displaying meeting title, date/time, language badge, duration, preview summary, and tap action to open details.
7. **ChatBubble**: Message bubble (user vs local LLM) styled in soft blue and lilac for Q&A on past meetings.

---

## 3. Application Screen Specifications

### Screen 1: Model Download Check (DownloadCheckScreen)
- **Header**: Title "Setting up local AI", subtitle explaining that models are saved directly on the device.
- **Content**: 
  - List of ModelDownloadCard items (1. Speech-to-Text Whisper Engine, 2. Local LLM Engine).
  - Overall progress bar.
- **Footer**: AppButton ("Continue") enabled only when all models report status as Ready.

### Screen 2: Privacy & Onboarding Explanation (PrivacyInfoScreen)
- **Visuals**: Clean illustration or icon combining a padlock, mobile device, and shield using Green and Lilac accents.
- **Content**:
  - Title: "Your Privacy is Absolute".
  - Bullet points highlighting:
    - Zero data leaves your device.
    - No internet connection required during processing.
    - Notice: "Local processing may take a few moments depending on hardware capability."
- **Footer**: AppButton ("Get Started").

### Screen 3: Home / Meetings Dashboard (HomeScreen)
- **Header**: App title ("Local AI Meetings"), search bar, and settings icon button.
- **Content**:
  - Top PrivacyBadge ("100% Offline Mode Active").
  - Filter chips (All, Spanish, English).
  - List of past meetings using MeetingCard. Empty state illustration when no meetings exist.
- **Floating Action Button (FAB)**: Prominent circular button (Primary Blue) with a microphone icon to start a new meeting.

### Screen 4: Active Recording Screen (RecordingScreen)
- **Note**: Screen must prevent auto-sleep while active.
- **Header**: Dynamic meeting title, elapsed time timer (e.g., "00:14:25"), and language selector pill.
- **Center Visual**: Full-width smooth waveform animation generated via AudioWaveformWidget pulsing to live audio level.
- **Live Feedback**: Real-time transcribed text preview appearing in soft scrolling bubbles below the waveform.
- **Footer Controls**: Red/Blue action buttons for "Pause" and "Stop & Process Meeting".

### Screen 5: AI Processing Pipeline Screen (ProcessingScreen)
- **Header**: "Processing Meeting Locally", subtitle "Please keep the app open".
- **Content**: Vertical step progress using ProcessingStepTile:
  1. Segmenting audio into 30s overlapping chunks.
  2. Transcribing audio with Whisper STT.
  3. Removing overlaps & attributing speakers with Local LLM.
  4. Generating structured minutes.
- **Visual**: Ambient pulsing lilac background glow behind the active step.

### Screen 6: Meeting Details & Q&A (MeetingDetailScreen)
- **Header**: Meeting Title, Date, Export Action Button (Markdown/Text).
- **Tab Bar / View**:
  - **Tab 1 (Summary & Minutes)**: Structured output (Key Points, Action Items, Speaker 1 / Speaker 2 breakdown).
  - **Tab 2 (Ask AI / Q&A)**: Interactive chat input using ChatBubble components where the user can query the local LLM about this specific transcript.