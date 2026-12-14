# Project Definition: Local AI Meeting App (Edge AI)

## 1. Definition and General Overview
A mobile application developed in **Flutter** designed to record meetings, transcribe content **100% locally** on the device (without sending data to external servers), and process the information using local language models. 

The application utilizes sliding audio windows with overlap (*chunk overlapping*) to prevent context loss between fragments, supports multiple languages (such as Spanish and English) via auto-detection or manual selection, and is capable of structuring information, removing duplications, estimating different speakers (*LLM-assisted diarization*), and allowing offline interactive Q&A over past transcripts.

---

## 2. State Architecture, Design System & Navigation
- **Riverpod**: Used as the global and local reactive state manager (handling model downloads, audio buffers, pipeline progress, and meeting history).
- **GoRouter**: URL-based declarative router managing navigation transitions across all screens.
- **Design System & Aesthetics ("Private Ambient Intelligence")**: Built for zero-trust, completely on-device acoustic intelligence balancing rigorous local execution with serene productivity.
  - **Color Palette**: Sophisticated multi-tier palette featuring Deep Blue primaries (`#004ac6`, `#2563eb`), Intelligence Lilac for AI operations (`#6b38d4`, `#8455ef`), Air-Gapped Shield Green for privacy indicators (`#006242`, `#10B981`), and calm off-white / purple-tinted ambient surfaces (`#faf8ff`).
  - **Typography**: Inter font family implementing precise tracking, font weights, and tabular numbers across display, headline, body, and label tiers.
  - **Spacing & Layout**: Structured around a 4px/8px modular scale with responsive margins (`1rem` to `1.5rem`), clean vertical hierarchies, and fluid shapes (`rounded-DEFAULT` up to `rounded-full` pill shapes).

---

## 3. Packages and Versions (Latest)
List of main dependencies and their latest versions:

* **`flutter_edge_ai`**: `^2.4.1` (Core for initialization and management of local AI backends).
* **`flutter_edge_ai_litertlm`**: `^1.15.0` (Inference of Large Language Models / local LLMs optimized with LiteRT).
* **`flutter_edge_ai_speech`**: Latest stable version compatible for running Speech-to-Text (STT) models.
* **`flutter_riverpod`** / **`hooks_riverpod`**: Latest stable version (Reactive state management).
* **`go_router`**: Latest stable version (Declarative routing).
* **`record`**: Latest stable version (Raw PCM audio recording).
* **`path_provider`**: Latest stable version (Local file storage management).
* **`flutter_foreground_task`**: Latest stable version (Background process execution).
* **`wakelock_plus`**: Latest stable version (Keeps screen active during recording screen).

---

## 4. System Flow Diagram

The complete end-to-end user and technical flow:

- Onboarding & Model Download Verification Screen
- Privacy Information & Hardware Notice Screen
- Home Dashboard (Meeting History List + Floating Action Button)
- Language Selection & Active Recording Screen (Wakelock enabled, CustomPainter Waveform)
- Overlap Audio Chunking (30s windows with 5s overlap)
- Asynchronous Local Whisper STT Processing
- AI Processing Pipeline Screen (Visual step-by-step progress update)
- Local LLM Pipeline (Deduplication -> Speaker Diarization -> Summary Generation)
- Navigation to Meeting Detail & Interactive Q&A Screen

---

## 5. Project Directory Structure (Clean Architecture)

lib/
├── main.dart                        # Application entry point
└── src/
    ├── ui/                          # Design system tokens, variables, and UI components
    │   ├── theme/
    │   │   ├── app_colors.dart      # Colors from Stitch specification (surface, primary, lilac, green, etc.)
    │   │   ├── app_typography.dart  # Inter font configurations (display, headline, body, label weights & tracking)
    │   │   ├── app_spacing.dart     # Gutter, margin, and space scales (4px/8px modular scale)
    │   │   └── app_rounded.dart     # Radius tokens (sm, md, lg, xl, full)
    │   └── components/              # Reusable UI Components (docs/design/old/ui_component_kit_design_catalog)
    │       ├── app_button.dart
    │       ├── privacy_badge.dart
    │       ├── model_download_card.dart
    │       ├── audio_waveform_widget.dart
    │       ├── processing_step_tile.dart
    │       ├── meeting_card.dart
    │       ├── chat_bubble.dart
    │       └── ...
    ├── core/
    │   ├── ai/
    │   │   ├── ai_manager.dart      # LiteRT and model setup
    │   │   ├── stt_service.dart     # Whisper model inference
    │   │   └── llm_service.dart     # Local LLM summary & Q&A inference
    │   ├── audio/
    │   │   ├── audio_recorder.dart  # Microphone capture
    │   │   └── chunk_processor.dart # Overlap engine
    │   └── router/
    │       └── app_router.dart      # GoRouter configuration
    └── features/
        ├── onboarding/
        │   └── presentation/
        │       ├── download_check_screen.dart
        │       └── privacy_info_screen.dart
        └── meeting/
            ├── providers/
            │   └── meeting_provider.dart
            ├── models/
            │   ├── meeting_chunk.dart
            │   └── meeting_session.dart
            └── presentation/
                ├── home_screen.dart
                ├── recording_screen.dart
                ├── processing_screen.dart
                └── meeting_detail_screen.dart

---

## 6. Detailed Screen Breakdown & App Behavior

### A. Initialization & Model Verification
When opened, the app checks if Whisper-Tiny and the LiteRT-LM models exist locally. `DownloadCheckScreen` tracks progress with `ModelDownloadCard` items utilizing design system tokens (`surface-container`, `primary`, etc.). Once validated, users proceed to `PrivacyInfoScreen` explaining that processing is 100% offline and local hardware performance affects processing duration.

### B. Home Dashboard & Recording Phase
`HomeScreen` displays past meetings via `MeetingCard` items and a primary blue Floating Action Button. Tapping record navigates to `RecordingScreen`, enabling `wakelock_plus` to keep screen on. A custom `AudioWaveformWidget` provides live frequency visual feedback while audio is segmented into 30-second PCM chunks with 5-second overlaps.

### C. Processing Pipeline & Local AI
Upon ending recording, `ProcessingScreen` tracks progress using `ProcessingStepTile` widgets:
1. Whisper STT translates audio chunks to text.
2. Local LLM cleans overlapping phrases, estimates speaker turns, and creates structured minutes.

### D. History, Review & Offline Q&A
Saved meetings appear on `HomeScreen`. Opening a meeting loads `MeetingDetailScreen`, offering both the structured summary tab and an interactive chat tab to query the local LLM regarding meeting context using styled `ChatBubble` components.