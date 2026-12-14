# TODO - Local AI Meeting App

## Completed
- [x] Project analysis and documentation review
- [x] Create docs/planning/plan.md with implementation plan
- [x] Create docs/agents.md with work guidelines
- [x] Initialize git repository
- [x] Update pubspec.yaml with required dependencies
- [x] Create design system tokens (colors, typography, spacing, rounded, theme)
- [x] Create UI components (AppButton, PrivacyBadge, ModelDownloadCard, AudioWaveformWidget, ProcessingStepTile, MeetingCard, ChatBubble, EmptyState)
- [x] Create data models (MeetingSession, MeetingChunk)
- [x] Create core infrastructure (ChunkProcessor, AppRouter, Meeting providers)
- [x] Create onboarding screens (DownloadCheckScreen, PrivacyInfoScreen)
- [x] Create meeting screens (HomeScreen, RecordingScreen, ProcessingScreen, MeetingDetailScreen)
- [x] Update main.dart with Riverpod and GoRouter
- [x] Implement audio recording with record package (16 kHz mono WAV)
- [x] Implement local storage for meetings (shared_preferences/path_provider)
- [x] Implement model download functionality (LLM + Whisper with progress)
- [x] Add error handling
- [x] Add required permissions (Android manifest, iOS Info.plist)
- [x] Whisper STT integration (flutter_edge_ai_speech, chunked transcription pipeline)
- [x] Design docs aligned with canonical mockups (docs/design/old/design_desc.md + docs/design/DESIGN.md notes)
- [x] Parse LLM analysis JSON (tolerant parser: summary/keyPoints/actionItems/speakerSegments)
- [x] Language picker on RecordingScreen (Whisper codes, persisted, honest 'auto' labelling)
- [x] UI alignment to mockups: tokens + radii + Inter font + all 8 components
- [x] UI alignment to mockups: all 6 screens redesigned
- [x] Bottom tab bar (Meetings/Record/Models/Settings) + Models & Settings screens
- [x] Functional search/filters on Home; functional Q&A chat + exports on Detail

## In Progress
- [ ] Test STT + LLM pipeline on device/simulator

## Pending
- [ ] Report background_downloader #529 evidence + deterministic-taskId duplicate finding upstream
- [ ] Report Dart SDK issue: user-set Accept-Encoding (and Range) silently dropped on redirects — the pre-populated `accept-encoding: gzip` default wins (`_openUrlFromRequest` copies headers only when absent)
- [ ] Evaluate Whisper base int8 (~142 MB) vs Tiny for multilingual accuracy
- [ ] Add app icons and splash screen

## Notes
- Following Clean Architecture structure
- All processing must be 100% local/offline
- Using Private Ambient Intelligence design system

## Phase History (completed)
- Phase 7: Core functionality (recording, storage, AI services, downloads, permissions)
- Phase 8: UI integration (all screens connected to real services/providers)
- Phase 9: Polish, permissions & analysis fixes
- Phase 10: UI redesign to match exact designs (privacy onboarding, meetings dashboard, icon fallbacks)
- STT integration (2026-10-29): Whisper via flutter_edge_ai_speech, real transcription pipeline
