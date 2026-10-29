# TODO - Local AI Meeting App

## Completed
- [x] Project analysis and documentation review
- [x] Create PLAN.md with implementation plan
- [x] Create WORKING.md with work guidelines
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

## In Progress
- [ ] Test STT + LLM pipeline on device/simulator

## Pending
- [ ] Parse LLM analysis JSON responses (summary/keyPoints/actionItems/speakerSegments currently canned)
- [ ] Language picker on RecordingScreen (Whisper output language; 'auto' falls back to 'en')
- [ ] Live/streaming transcription during recording (currently batch after stop)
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
