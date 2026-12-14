# Plan for Local AI Meeting App Implementation

## Project Status
This is a Flutter project for a local AI meeting assistant that records, transcribes (100% offline), and processes meetings using local LLMs. The design specifications and structure are defined in the `docs/` folder.

## Goal
Build the complete application following the specifications in:
- `docs/architecture.md` - Project definition, architecture, packages
- `docs/design/old/design_desc.md` - UI/UX specifications, components, screens  
- `docs/design/DESIGN.md` - Complete design system (colors, typography, spacing, components)

## Implementation Plan

### Phase 1: Project Setup & Infrastructure
- [ ] **1.1 Git Setup** - Initialize git repo, create initial commit
- [ ] **1.2 Review & Update Dependencies** - Update pubspec.yaml with latest compatible versions of required packages:
  - `flutter_riverpod`, `hooks_riverpod` (state management)
  - `go_router` (navigation)
  - `record` (audio recording)
  - `path_provider` (file storage)
  - `flutter_foreground_task` (background tasks)
  - `wakelock_plus` (keep screen awake)
  - `flutter_edge_ai_speech` (STT) - check availability
  - Ensure compatibility with existing `flutter_edge_ai`, `flutter_edge_ai_litertlm`
- [ ] **1.3 Create Documentation** - Create `docs/agents.md` with work guidelines, update as needed
- [ ] **1.4 Create TODO Tracking** - Create `docs/planning/todo.md` to track progress

### Phase 2: Design System Implementation
Create design tokens in `lib/src/ui/theme/`:
- [ ] **2.1** `app_colors.dart` - Color palette from DESIGN.md (surface, primary, secondary/lilac, tertiary/green, etc.)
- [ ] **2.2** `app_typography.dart` - Inter font styles (display-lg through label-sm)
- [ ] **2.3** `app_spacing.dart` - Spacing scale (4px/8px modular scale)
- [ ] **2.4** `app_rounded.dart` - Border radius tokens
- [ ] **2.5** `app_theme.dart` - ThemeData configuration using tokens
- [ ] **2.6** `theme.dart` - Barrel export file

### Phase 3: Reusable UI Components
Create components in `lib/src/ui/components/` per docs/design/old/design_desc.md:
- [ ] **3.1** `app_button.dart` - Primary (blue), Secondary (lilac outlined), Success (green) variants with loading state
- [ ] **3.2** `privacy_badge.dart` - Pill-shaped "100% Offline & Private" with lock icon
- [ ] **3.3** `model_download_card.dart` - Download status card with progress bar, size, status
- [ ] **3.4** `audio_waveform_widget.dart` - CustomPainter animated waveform (blue/lilac gradient)
- [ ] **3.5** `processing_step_tile.dart` - Timeline step (Pending/In-Progress/Completed)
- [ ] **3.6** `meeting_card.dart` - Meeting list item with metadata
- [ ] **3.7** `chat_bubble.dart` - User/AI chat bubbles
- [ ] **3.8** `empty_state.dart` - Empty state widget for home screen

### Phase 4: Core Infrastructure
- [ ] **4.1** Models: `lib/src/features/meeting/models/meeting_session.dart`, `meeting_chunk.dart`
- [ ] **4.2** Audio: `lib/src/core/audio/audio_recorder.dart` (record package), `lib/src/core/audio/chunk_processor.dart` (30s chunks, 5s overlap)
- [ ] **4.3** AI Services: Enhance `ai_manager.dart`, `stt_service.dart`, `llm_service.dart` for meeting pipeline
- [ ] **4.4** Storage: Enhance `chat_storage.dart` or create `meeting_storage.dart` for persisting meetings
- [ ] **4.5** Router: `lib/src/core/router/app_router.dart` with GoRouter (all routes)
- [ ] **4.6** Providers: `lib/src/features/meeting/providers/meeting_provider.dart` with Riverpod

### Phase 5: Feature Screens
- [ ] **5.1** Onboarding - `lib/src/features/onboarding/presentation/download_check_screen.dart`
- [ ] **5.2** Onboarding - `lib/src/features/onboarding/presentation/privacy_info_screen.dart`
- [ ] **5.3** Home - `lib/src/features/meeting/presentation/home_screen.dart` with FAB, search, filters
- [ ] **5.4** Recording - `lib/src/features/meeting/presentation/recording_screen.dart` with wakelock, waveform, timer
- [ ] **5.5** Processing - `lib/src/features/meeting/presentation/processing_screen.dart` with pipeline steps
- [ ] **5.6** Meeting Detail - `lib/src/features/meeting/presentation/meeting_detail_screen.dart` with Summary tab and Q&A tab

### Phase 6: App Integration & Finalization
- [ ] **6.1** Update `lib/main.dart` - Setup Riverpod, GoRouter, Theme
- [ ] **6.2** Add assets if needed (fonts - Inter), check pubspec
- [ ] **6.3** Run formatting: `dart format .`
- [ ] **6.4** Run analysis: `flutter analyze`
- [ ] **6.5** Fix any issues found
- [ ] **6.6** Test build if possible

## Development Workflow
1. Before making changes, understand existing patterns
2. Follow Clean Architecture structure as specified
3. Use design system tokens consistently
4. Format code with `dart format` after changes
5. Run `flutter analyze` after significant changes
6. Commit after completing each logical unit/phase
7. Update docs/planning/todo.md and docs/agents.md as progress is made
8. Use latest stable package versions when possible; flag conflicts

## Notes
- All processing must be 100% local/offline
- Use existing packages: flutter_edge_ai, flutter_edge_ai_litertlm
- Follow the "Private Ambient Intelligence" design aesthetic
- Chunking: 30s windows with 5s overlap
- LLM-assisted diarization
