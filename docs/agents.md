# Working Guidelines

## Project Context
Local AI Meeting App - Flutter app for 100% offline meeting recording, transcription, and AI processing.

## Development Principles
1. **Local-first**: All processing must happen on-device, no network calls for transcription/summarization
2. **Follow the design system**: Use tokens from `lib/src/ui/theme/` consistently
3. **Clean Architecture**: Follow the structure specified in docs/architecture.md
4. **Code quality**: Always format and analyze after changes
5. **Incremental commits**: Commit after each logical unit of work
6. **Documentation**: Keep this file and docs/planning/todo.md updated

## Workflow
1. Read relevant docs and existing code before starting
2. Plan the implementation
3. Make changes
4. Run `dart format .`
5. Run `flutter analyze`
6. Fix any issues
7. Commit with descriptive message
8. Update docs/planning/todo.md and docs/agents.md

## Commands
```bash
# Format code
dart format .

# Analyze code
flutter analyze

# Get dependencies
flutter pub get

# Run app
flutter run
```

## Git Workflow
- Initialize repo if not exists
- Make atomic commits per feature/component
- Commit messages should be clear and descriptive

## Package Management
- Use latest stable versions when no conflicts
- Check pubspec.lock for current versions
- If conflicts arise, evaluate and document in commit/notes

## Design System Reference
- Colors: See docs/design/DESIGN.md
- Components: See docs/design/old/design_desc.md
- Full structure: See docs/architecture.md

## Notes
- Add notes here as we encounter issues or learn things

## Update - STT Integration (2026-10-29)
Whisper STT integrated end-to-end via flutter_edge_ai_speech 0.5.12:
- main.dart now bootstraps `FlutterEdgeAi.initialize` with `LiteRtLmEngine` + `LiteRtSttBackend` (previously never initialized)
- SttService real implementation: install (idempotent, re-activates across restarts), transcribeAudio (WAV → PCM → 30s/5s chunks → per-chunk transcribe → overlap-aware merge), recognizer closed in finally
- WavUtils: robust WAV parsing (extra chunks, odd padding) + 16 kHz/mono/16-bit validation; ChunkProcessor now chunks PCM, not raw file bytes
- DownloadCheckScreen downloads Whisper Tiny (~151 MB) with real progress
- ProcessingScreen runs the real pipeline (STT + LLM analysis with fallback summary when the LLM is unavailable); failed meetings are saved with error status
- MeetingSession gained `audioPath`; RecordingScreen stores the recording path
- Android minSdk raised to 30 (speech requirement)
- Design note: model_download_check design says "Whisper Small int8 / 140 MB" but the configured model is Whisper Tiny / 151 MB — UI labels reflect the real model. Whisper base int8 (~142 MB) is the closer multilingual option if more accuracy is needed.

## Update - UI Alignment to Mockups (2026-10-29)
Full visual pass: every screen now matches its canonical mockup (docs/design/old/<screen>/code.html — declared canonical over prose in docs/design/old/design_desc.md and docs/design/DESIGN.md):
- Tokens: AppRounded remapped to mockup Tailwind scale (xl=12, lg=8, md=6); AppColors gained the fixed variants; Inter bundled as assets (400/600/700)
- All 8 components redesigned per ui_component_kit_design_catalog (+ PulsingDot, WaveformSparkline)
- RecordingScreen: keep-awake banner, editable title, language pill (Whisper codes; 'auto' outputs English — honestly labelled), waveform card, Note/toast, lilac Pause + Stop controls
- ProcessingScreen: pipeline lives in ProcessingPipelineNotifier (Riverpod) — "Run in background" and "Cancel" are real; hero card + gradient progress + per-step status chips
- DownloadCheckScreen: MB-weighted progress, Storage & Performance Profile, bottom-pinned CTA
- HomeScreen: functional search/filters, real MeetingCard data, "New Recording" pill FAB, bottom tab bar (AppShell via StatefulShellRoute) + Models/Settings screens (no mockup — kept minimal)
- MeetingDetailScreen: segmented tabs, Key Takeaways/Action Items (tappable, persisted)/Speaker Breakdown (talk-time ratio), functional Q&A with local LLM, real exports (clipboard/share sheet via share_plus)
- LLM analysis now parsed (MeetingAnalysisParser: fences/prose/shape-drift tolerant); keyPoints persisted on MeetingSession
- Decisions: no live transcript preview (removed from spec + TODO); diarization is LLM-assisted (no third download card); summary folded into Key Takeaways card

## Update - Whisper download stall fix (2026-11-02)
Symptom: Gemma (first task) downloaded fine; Whisper stayed TaskStatus.enqueued forever with no error. Root cause: background_downloader#529 — iOS 18.4+/26 can leave a task enqueued/idle (>100 MB files reported); flutter_edge_ai's watchdog only arms after a pause, so an initial stall waits forever.
Fixes (commit bc3709d):
- background_downloader forced to 9.6.5 (direct dep; 2026-10-29 release with iOS bug fixes)
- New core/downloads/stall_guard.dart — runInstallWithStallGuard: no-progress watchdog (90 s default, 150 s LLM) cancels via CancelToken, retries once, then throws a clear TimeoutException
- Applied to SttService.install + ModelService.downloadModel; DownloadCheckScreen shows per-card error chips + retry hint

## Update - Whisper bypasses background_downloader (2026-11-02, commits c9f3f38 + 7c4289c)
9.6.5 did NOT fix the stall, and the guard's cancel + re-enqueue did not un-stick the iOS URLSession (retry stalled identically; error UI confirmed working). Root fix:
- flutter_edge_ai stack bumped: 2.5.5 / litertlm 1.19.1 / speech 0.5.13
- New core/downloads/http_model_downloader.dart: own dart:io HttpClient streaming download (redirects, byte progress, stall-guard cooperation, partial cleanup)
- SttService.install(): early-return if installed; else own-download to Documents/models/ + installStt().modelFromFile().tokenizerFromFile() — registered for isModelInstalled, active model restores across restarts; network reinstall after fromFile is avoided (package throws ModelStorageException for that)
- Gemma keeps the package downloader (first task always worked; guard as backstop)

## Update - All model downloads bypass background_downloader (2026-11-02)
Even after the simulator restart, the LLM download stalled `enqueued`-forever
as the FIRST task of a fresh install — with flutter_edge_ai 2.5.4 AND 2.5.5
(verified: smart_downloader.dart is byte-identical between them; the 2.5.5
expectedSize/probe features are opt-in and TTS-only, inert for us). The
deterministic taskIds also make the stall guard's retry a duplicate enqueue,
which the iOS URLSession never picks up. Conclusion: bdl#529 is real and
conditions-dependent; our own HttpClient (proven with Whisper's 151 MB) is
the reliable path.
- http_model_downloader.dart: Range resume added (.part files; 206 appends,
  200 restarts clean, stalls/cancels keep the prefix — critical for the
  2.59 GB LLM)
- ModelService.downloadModel: gate isInstalled -> own HTTP download ->
  installModel(...).fromFile(); stall guard (150 s, byte-level touch)
- background_downloader direct dependency removed (transitive again;
  no model download uses it now)
- Both models now download with real byte-level progress regardless of
  first/second task position

## Update - iOS mic crash was a malformed Info.plist (2026-11-02)
Crash on entering the recording screen: __TCC_CRASHING_DUE_TO_PRIVACY_VIOLATION__
(diagnosed from ~/Library/Logs/DiagnosticReports/Runner-*.ips). The
NSMicrophoneUsageDescription entry sat AFTER </plist> in ios/Runner/Info.plist
(outside the XML document) since the initial commit — grep found the text but
plutil/Xcode ignored it, so the built app never had the key. Latent until the
recording screen was first reached (models had blocked onboarding until now).
Fixed by moving the key inside the root dict; verified with PlistBuddy on the
built app.

## Update - Tokenizer was saved as gzip; downloads now demand identity (2026-11-02)
STT load failed: "Failed to decode data using encoding 'utf-8'" on
tokenizer.json. Diagnosis from the file itself: it started with the gzip magic
(1f 8b 08) — 662 KB of compressed body instead of the 2,480,466-byte JSON
(HF gzips SMALL files whenever the client accepts gzip, and Dart's HttpClient
advertises gzip by default even with autoUncompress off — the same gotcha the
package's own size-probe documents and fixes with Accept-Encoding: identity).
The .tflite and .litertlm were verified byte-exact and healthy (large files
are not compressed). The package only checks file EXISTENCE on install, so
the corrupt tokenizer registered fine and exploded at load — and our
isInstalled() gate would never re-download it.
Fixes:
- http_model_downloader: Accept-Encoding: identity on every request; a 206
  must continue exactly at the partial's end (Content-Range verified, else
  the partial is dropped and the attempt restarts)
- Health checks: looksLikeGzip / isHealthyTokenizerFile (plain UTF-8 JSON) /
  isHealthyModelFile
- SttService.install + ModelService.downloadModel are self-healing: installed
  models get their files checked, and a bad file is re-downloaded IN PLACE
  (same path the manager's records point at — no reinstall, no record
  surgery; the healthy 151 MB model is not re-downloaded)

## Update - identity was NOT enough: Dart drops it on redirects (2026-11-02)
After a full app wipe + reinstall the tokenizer arrived gzip-compressed
AGAIN with the identity fix live (kernel_blob.bin verified to contain the
new-code literals; on-disk file fresh from that session, 662,073 B gzip).
Root cause, confirmed in the Dart SDK source (dart-sdk/lib/_http/
http_impl.dart):
- _HttpClientConnection.send pre-populates EVERY request with
  "accept-encoding: gzip" (line 2311)
- _openUrlFromRequest copies the previous request's headers onto the
  redirected request ONLY when the new request does not already carry the
  header (request.headers[header] == null, line 3108)
- so a user-set "Accept-Encoding: identity" travels on hop 1 (HF answers
  307) but hop 2 goes out with the default gzip — and HF gzips small files.
  curl with identity gets raw bytes because curl re-sends headers on every
  redirect. Same mechanism can drop Range on redirects (LLM resume silently
  degraded to full re-downloads).
Fixes:
- http_model_downloader now follows redirects MANUALLY (max 10, loop
  detection, drain of 3xx bodies): identity + Range re-applied on EVERY hop
- safety net: a completed body that still starts with gzip magic is
  decompressed into the destination (gzip.decoder) instead of persisted;
  a gzip .part is never Range-resumed (deleted, restart from zero)
- downloadHealthyFile: download -> health-check -> bounded retries (3)
  BEFORE the file is used or registered — closes the systemic hole where a
  fresh install registered whatever arrived (the package only checks
  existence); both SttService.install and ModelService.downloadModel use it
- RecordingScreen UI honesty: the timer/REC pill/waveform only tick once
  the recorder truly runs (before, they started on screen entry — "recording"
  while the mic permission dialog was still open); Stop before a real start
  resets instead of creating an empty meeting; Pause is inert until then
- pill shows READY when not recording (small deviation from the mockup,
  which only depicts the recording state)

## Update - Speaker Breakdown bar crashed the detail screen (2026-11-02)
First end-to-end pipeline run SUCCEEDED (record → Whisper → LLM analysis),
and opening the meeting detail exploded: "BoxConstraints forces an infinite
width" from meeting_detail_screen.dart:754 — the detail had never rendered
with real data before. Root cause: the talk-share bar was a Row of
FractionallySizedBox(widthFactor: share) — a Row measures non-flex children
with UNBOUNDED width, and widthFactor needs a bounded parent width. Fixed
with Expanded(flex: share-per-mille) per speaker, which distributes the
bounded width proportionally — the same percentage segments as the mockup
(docs/design/old/meeting_details_and_q_a/code.html: 62%/38% bar). The other two
FractionallySizedBox uses (download check, processing) sit inside a Stack
(bounded) and are fine; scanned the detail for remaining
widthFactor/infinity/IntrinsicWidth patterns — clean.

## Update - Plan de acción + Fase 1 bugs (2026-11-02)
Created docs/planning/action-plan.md (root) from the user's post-first-run feedback —
7 phases: bugs, language E2E, per-meeting persistence, detail UX, live
recording (real waveform + notes), Models overhaul (whisper base default,
custom HF URLs with swap flow), Settings wipe-all. User decisions recorded
in the doc (JSON per meeting, whisper base 290 MB default, LLM output in
transcript's language, total reset, notes in Summary tab, no HF token).
Fase 1 implemented:
- Second recording never processed: run() guarded on `currentStep > 0`,
  which stays 5 after the first run's _discard → second run returned
  immediately with the stale state. Fixed: real `running` flag in
  ProcessingState + full state reset at the start of every run.
- Meeting order: storage saves append to the array end → loads came back
  oldest-first; loadMeetings() now sorts by createdAt desc.
- Home search had no debounce (onChanged → setState per keystroke, full
  transcript scan); 300 ms Timer debounce now.
- Detail tab chips "went gray then changed": the 150 ms AnimatedContainer
  cross-fade left BOTH segments unselected mid-transition; instant
  Container switch now.
- Tilde duplication ("´ó") in Ask AI: hypothesis = simulator + Mac
  hardware keyboard dead keys; awaiting user verification (no code change).

## Update - Fase 1 verified; tilde fix + plan docs (2026-11-02)
User verified all Phase 1 fixes. The tilde duplication persisted and is NOT
just the simulator artifact (only that TextField, other Flutter apps fine),
so a defensive fix went in: DeadKeySanitizingFormatter (ui/components) drops
a spacing accent (´ ` ¨ ^ ~) when it lands immediately before a letter —
exactly the "´ó" signature — leaving everything else untouched. Applied to
the three free-text fields (Ask AI chat, Home search, title editing). Also:
user archived the mockups under docs/design/old (historical reference);
references in docs/agents.md and docs/planning/action-plan.md updated; the mixed commit was
split (c95b753 move, 4dc8f6f fase 1).

## Update - Fase 2: language end-to-end + whisper base default (2026-11-02)
Why the analysis came out in English on a Spanish recording: two stacked
causes — Whisper's 'auto' default transcribes INTO English (documented,
honestly labelled in the picker), and the LLM prompt was English-only with
no output-language instruction. Fixes:
- llm_service: analysis prompt now asks for "title" (3-6 words) and
  "speakers" [{name, role}] alongside the previous fields, and demands
  everything be written in the SAME LANGUAGE as the transcript; Q&A prompt
  answers in the context's language too. MeetingAnalysis + tolerant parser
  extended (title, SpeakerRoleResult; graceful degradation as always).
- meeting_session: new persisted SpeakerRole {name, role} list
  (speakerRoles) — populated by the pipeline, rendered in Fase 4.
- processing_provider: the completed meeting takes the LLM title; fallback
  "Meeting — <Mon D, YYYY>" when the LLM gives none (also for failed
  meetings, no more bare "New Meeting").
- whisper_model_config: default is now Whisper Base f32 (290,082,636 B,
  litert-community/whisper-base) — far more robust than tiny on long
  recordings. The multilingual tokenizer is shared across whisper
  tiny/base/small, and litert-community/whisper-base ships none (404), so
  the tokenizer URL stays the tiny repo's.
- stt_service: installations that already have tiny keep it —
  installedModelFileName() recognizes base OR legacy tiny, install()
  self-heals whichever is actually installed (in place, same records); only
  fresh installs download base. Deliberate swaps come in Fase 6.
- Screens updated from "Whisper Tiny / 151 MB" to "Whisper Base / 290 MB"
  (models, download check, home engine tag).

## Update - Fase 3: one JSON file per meeting (2026-11-02)
The single meetings.json array meant: every save re-read + re-wrote the
whole history (transcripts included), and one corrupted write could take
EVERY meeting down. MeetingStorage rewritten:
- Documents/meetings/<id>.json per meeting; save/delete touch exactly one
  file; a corrupt file costs one meeting, not the history
- writes are atomic: <id>.json.tmp then rename over the target (rename
  replaces atomically) — no truncated JSON can replace a good one
- loadMeetings() sorts by createdAt desc (newest first by construction)
- one-time migration on first load: the legacy meetings.json is imported
  into per-meeting files (existing files win) and renamed to
  meetings.json.bak — never read again, kept as an on-disk safety net;
  an unreadable legacy file is left in place and retried next load
- dead code removed: saveMeetings(list) and getAudioDirectory() had no
  callers
- MeetingSession gains persisted `notes` (recording notes, Fase 5) with
  tolerant fromJson (absent -> empty, old data keeps loading)

## Update - Fase 2 hotfix: 2048-token context budgets (2026-11-02)
User's first long-ish Spanish meeting exposed the Gemma E2B context window
(2048 tokens SHARED between prefill and generation):
- analysis: the prompt (instructions + full transcript) ate the window, the
  model cut the JSON mid-string ("summary": the speaker argue... — no
  quotes, no actionItems/speakers) and the tolerant parser fell back to a
  raw excerpt, so Key Takeaways showed broken JSON
- Q&A: "Prefill input length exceeds available state entries (remaining
  capacity: 742)" — the whole transcript as context overflowed before
  answering
Fixes:
- llm_service: documented char budgets (~4 chars/token) — analysis
  transcript clamped to 4000 chars, Q&A context to 3500 (cut marked in the
  prompt); analysis prompt compacted
- Q&A context is now COMPOSED, not raw: summary + key points + action
  items first (most signal per token), transcript excerpt last — the clamp
  lands on the transcript tail (detail screen's _qaContext)
- salvage parser: when the JSON is truncated/malformed, complete fields
  are rescued by regex (title/summary/keyPoints/actionItems; validated
  against the user's real broken output) instead of losing everything to
  an excerpt; missing fields degrade to the pipeline's own fallbacks
Known limitation (documented in plan_de_accion): long meetings are
analyzed over their opening (~5 min of speech); the full transcript is
still saved and searchable. Bigger windows arrive with custom models
(Fase 6); map-reduce analysis is a possible future improvement.

## Update - Fase 4: meeting detail UX (2026-11-02)
- 'Share Text' -> 'Share Summary' (it shares the summary; label lied)
- Meeting title moved to the AppBar: tap it (or the pencil beside it) to
  rename via bottom sheet (TextField, 80-char cap, dead-key sanitizer,
  keyboard-aware padding); persists through updateMeeting. The body keeps
  badge + metadata + export row.
- RecordingScreen: the editable title row is GONE (the LLM titles
  meetings; user renames from the detail) — the language picker pill
  moved to the AppBar next to the Offline pill; _editTitle/_meetingTitle
  removed; the initial session title is a placeholder the pipeline always
  overwrites (LLM title or date fallback)
- Speaker Breakdown: each speaker card now shows the LLM-assigned
  conversational role (Fase 2 data, matched by name) under the name, in
  the transcript's language; participant count was already in the header
- Chat input: the decorative dictation mic is gone — the left badge is now
  an AI marker (Icons.auto_awesome, primary color)
- New 'Notes' card in the Summary tab (between Action Items and Speaker
  Breakdown) rendering the recording notes as simple bullets; hidden when
  the meeting has none (Fase 5 creates them)

## Update - Fase 5: live waveform + recording notes (2026-11-02)
- AudioRecorderService.loudnessStream(): record 5.2.1's
  onAmplitudeChanged (dBFS) mapped to 0.0-1.0 (~[-45, 0] range, infinite
  treated as silence), sampled every 160 ms — the screen never touches
  the record package types.
- AudioWaveformWidget accepts `levels` (live loudness, newest last): when
  present the bars render the sound ACTUALLY being heard — no decorative
  jitter in that mode; bars now right-aligned so the newest sample lands
  on the right edge. Without levels it keeps the mockup jitter (collapsed
  when not animating). Same visual style (pill bars, palette colors).
- RecordingScreen: subscription starts when the recorder truly starts,
  values ignored while paused, rolling buffer of 64; subscription
  cancelled and buffer cleared on stop/reset/dispose.
- Note button: bottom sheet with a writable box per tap (autofocus,
  multi-line, dead-key sanitizer, keyboard-aware padding); only notes with
  content are kept, the button shows a count ('Note · 2'), and the notes
  ride along with MeetingSession.notes when recording stops (rendered by
  the Fase 4 Notes card). The old 'Timestamp pinned' toast is gone —
  notes carry no timestamps by design.

## Update - Fase 5 hotfix: waveform bars were frozen (2026-11-02)
User report: notes worked, the waveform never moved. Root cause (ours,
not the plugin — record_ios does enable metering, updateMeters and
averagePower): the screen mutated _liveLevels IN PLACE (same list
identity forever), and both the widget's didUpdateWidget and the
painter's shouldRepaint compare by identity — the fresh data was never
seen, and once the first sample arrived _tick() started returning early,
freezing the bars on the last decorative jitter.
Fix:
- the screen sends a FRESH list per rebuild (List.of(_liveLevels), ≤64
  doubles every 160 ms — free)
- the widget paints the caller's list DIRECTLY in live mode (no internal
  copy, no identity comparisons to get wrong); didUpdateWidget only stops
  the jitter when live data is present
- the fresh-list contract is documented on the widget itself

## Update - Fase 5 hotfix 2: waveform sensitivity (adaptive gain) (2026-11-02)
After the identity fix the bars moved, but normal speech barely lifted
them — the fixed dBFS mapping ([-45, 0]) assumed an input level the mic
never reaches (normal speech on the simulator/Mac mic sits far below
-30 dBFS). Replaced with ADAPTIVE normalization in loudnessStream(): dBFS
-> linear amplitude, divided by a slowly-decaying rolling peak (0.99 per
160 ms sample, ~11 s half-life) — bars keep contrast at ANY input level.
A peak floor of -40 dB (linear 0.01) caps the gain so room noise is never
amplified into a full-looking waveform: speaking normally rides at/near
1.0, pauses and background noise stay visibly low.

## Update - Fase 6: model swaps + custom HF models (2026-11-02)
Models screen overhauled; swap infrastructure in the services.
Infrastructure (verify flutter_edge_ai 2.5.5 APIs first):
- uninstallModel(String modelId) works BY FILE NAME and never touches
  fromFile files (ours to delete) — safe to call after the new model is
  active. uninstallStt() has NO name: it removes the ACTIVE STT (records
  of old model AND tokenizer) — so the STT swap uninstalls the old one
  BEFORE registering the new one.
- downloadHealthyFile early-exits when the destination is already on disk
  and healthy (re-swaps to a previously downloaded model are instant, and
  a swap interrupted after uninstall re-registers without re-downloading).
- SttService: customModelUrl/customTokenizerUrl (persisted selection);
  _activeTarget() = custom, else the installed model (legacy tiny keeps
  self-healing), else the default (base); install() converges to the
  TARGET (also recovers a swap interrupted after uninstallStt — it
  re-downloads nothing and re-registers); swapTo() = fetch (early-exit)
  → uninstallStt (old) → installStt (new, activates) → delete old model
  file (never the shared tokenizer slot); service state flips to the new
  selection, default when the URLs are the bundled ones.
- ModelService.swapTo(config): fetch → dispose live chat/model →
  installModel fromFile (registers+activates) → uninstallModel(old name)
  → delete old file; same-config swaps just self-heal.
- CustomLlmModel (model_config): Gemma-family .litertlm from a direct HF
  file URL, fileName derived from the URL; run params mirror the default
  (the container drives them).
- ModelPreferences (new): persists custom_llm_url / custom_stt_model_url
  / custom_stt_tokenizer_url; applyAtStartup() restores the selection
  into the services before anything checks/installs (main.dart) — custom
  models get the same self-heal/startup treatment as the defaults.
- ModelsScreen: sections Speech-to-Text / Reasoning LLM; Whisper Base
  (default), Tiny (with "on disk → instant" detection), Custom STT card,
  Gemma, Custom LLM card. Active chips, per-operation progress, inline
  errors. Every switch asks for confirmation first (both models coexist
  on disk+memory until the new one activates). Custom forms are bottom
  sheets with fields PRE-FILLED with the bundled model URLs and inline
  validation (https, huggingface.co, resolve/main, correct extension;
  public repos only — no token, by decision). Selection persists on
  success only.

## Update - Fase 6 hotfixes: chat overflow + recording duration (2026-11-02)
User testing (swap tiny→base worked; base is ~2x slower per chunk than
tiny — the expected accuracy/robustness trade-off, tiny stays one swap
away) surfaced two real bugs:
- Ask AI died after a few turns with "chosen prefill work group size
  exceeds available state entries" then a cascading "Task failed with
  state 7": the chat SESSION accumulated turns on top of each full
  prompt until the 2048-token window overflowed. ModelService.freshChat()
  now closes any previous session and creates a new one — every request
  (analysis AND Q&A) is self-contained, all context rides in the prompt.
  AiManager.loadModels no longer creates a long-lived chat.
- The recording timer never cancelled a previous Timer.periodic (two
  starts would double-speed the counter), and the meeting's durationMs
  came from that UI counter — which loses ticks whenever the app is
  unfocused. Now _startTimer() cancels any previous timer, and durationMs
  is computed from the recorded WAV itself (16 kHz mono 16-bit →
  (bytes-44)/2 samples), with the counter as last-resort fallback.
- Counter carried over between recordings (user confirmed: live
  stopwatch misbehaving, processing duration correct): the screen lives
  in the shell tab whose STATE PERSISTS — _seconds was never reset after
  a completed recording (only on the "stop without recording" path), so
  the next recording started its stopwatch from the previous total; the
  pending NOTES also leaked into the next meeting. Now every new
  recording starts from a full reset (_seconds, _isPaused,
  _pendingNotes).

## Update - Fase 7: delete-all in Settings (2026-11-02) — plan complete
AppReset.wipeAll() (core/storage/app_reset.dart), order matters: close our
live LLM handles → uninstall registrations (LLM by NAME — active (possibly
custom) + default; STT via uninstallStt() which always targets the ACTIVE
model) → reset in-memory service state to defaults → delete
Documents/{models,audio,meetings} + the legacy meetings.json and its .bak
→ prefs.clear() (language, onboarding, custom selection).
Settings gains a destructive zone: "Delete all content" opens a popup
detailing the FULL scope (meetings/notes/transcripts, audio, downloaded
models — must be re-downloaded —, preferences) with a no-undo warning; on
confirm: wipe → invalidate meetingProvider (reloads empty) →
resetOnboarding() → context.go(privacyInfo) — the router redirect then
enforces the fresh-install flow (privacy → download-check) because the
flag is false and the models are gone.
All 7 phases of docs/planning/action-plan.md are now implemented; the tracking table
was also cleaned of leftover duplicate rows.

## Update - Fase 7 hotfix: red screen after delete-all (2026-11-02)
The wipe itself worked (user landed on the correct fresh-install flow),
but the app then crashed building HomeScreen: LateInitializationError
"_storage has already been initialized". Cause: ref.invalidate(
meetingProvider) re-runs build() on the SAME notifier instance, and the
notifier held a `late final` field assigned inside build() — the second
assignment threw and left the provider in error state.
Fixes:
- MeetingNotifier / OnboardingNotifier: `late final` → `late` (re-build
  safe; the other late finals in the app are widget AnimationControllers
  initialized at declaration — different, safe pattern)
- Settings: after the wipe, reload meetings the deterministic way —
  await loadMeetings() (state empty BEFORE navigating) instead of
  invalidating the provider mid-flow

## Update - Fase 8: RAG for Ask AI — hybrid retrieval (2026-11-03)
Why: Gemma E2B's 2048-token window meant long-meeting Q&A only saw the
transcript's opening — nothing from minute 40 was ever findable. Verified
first: flutter_edge_ai 2.5.5 ships a full embedder runtime
(installEmbedder().modelFromFile(), getActiveEmbedder(), embed(
EmbeddingInput.text(), taskType: retrievalQuery/retrievalDocument — the
official embeddinggemma-2 prefixes —, uninstallEmbedder()), and
litert-community/embeddinggemma-2-text-270m-litert-lm is a PUBLIC single
.litertlm file (164,626,432 B ≈ 157 MB) that rides the existing download/
health-check/fromFile infrastructure.
Built:
- TranscriptIndex (core/ai, pure Dart BM25): sentence-group chunks (~50
  words, 1-sentence overlap), ES/EN stopwords, BM25 scoring; each chunk
  knows its proportional minute (scaled to the REAL audio duration).
  Validated with a synthetic transcript: topical questions land on the
  right minutes, off-topic scores zero (falls back).
- EmbedderService (core/ai): additive install/uninstall (no swap — it
  coexists with STT/LLM), same self-heal pattern; loads per use and
  closes after embedding (no permanent RAM).
- RetrievalService (core/ai): hybrid ranking — cosine + BM25 fused with
  reciprocal rank fusion; per-meeting session cache (semantic vectors
  lazily on first question). Design fix found by testing: the semantic
  layer runs EVEN WHEN the lexical ranking is empty — a paraphrased or
  cross-language question shares no keyword with the transcript, exactly
  what semantic search solves (the first cut early-returned and never
  reached the embedder).
- Q&A context: summary + key points + action items + the 5 chunks
  RELEVANT TO THIS QUESTION, each tagged [~23]; the prompt demands minute
  citations in square brackets ("The budget was approved [23]"). The
  clamp stays as the last line of defense.
- Models screen: new SEARCH section with the EmbeddingGemma 2 card
  (install/remove with its own confirmations — additive, no coexistence
  warning).
- Chat callout is now REAL: "Semantic Search Active" vs "Lexical Search
  Active" (with a hint to install the embedder).

## Update - Fase 9: map-reduce analysis for long meetings (2026-11-03)
The analysis used to see only the transcript's opening (4000-char clamp) —
a 30-minute meeting was analyzed from its first ~5 minutes. Now
analyzeMeeting() map-reduces when the transcript exceeds the budget:
- sections split at sentence boundaries (~4000 chars each, cut looking
  back to the nearest sentence end within the last 20% of a section)
- MAP: one fresh-chat call per section — "3-5 short bullets: decisions,
  action items with owners, key facts and numbers, who argued what", in
  the excerpt's language (every call fits the 2048-token window)
- REDUCE: the original structured-analysis prompt over the section
  summaries (chronological, clamped to 3000 chars) — the whole meeting
  gets title/summary/keyPoints/actionItems/speakers
Short transcripts (≤ budget) keep the direct single call, unchanged.
Known limit: ~12 sections (≈1 h of speech) fit the fusion; longer
meetings clamp the tail — hierarchical compression noted as a future
improvement in docs/planning/action-plan.md.

## Update - Hotfix: language-picker bottom sheet overflow (2026-11-03)
User report: tapping "Transcription language" in Settings threw a RenderFlex
overflow of 44 px. Cause: the picker sheet was a non-scrollable
Column(min) — header 92 px + 7 ListTiles x 56 px + 8 px = 492 px against the
modal's ~448 px max height. The record screen's own picker (the pattern the
Settings sheet copied) had the SAME latent bug — never seen because the user
never opened it (which is exactly why their meeting stayed on 'auto').
Fix (both pickers): the options now live in a
Flexible -> ListView(shrinkWrap: true) — sizes to content when it fits,
scrolls when it doesn't, at any screen height and with any future number of
languages. Also updated the record-screen picker's stale subtitle: it still
said "'Auto' uses the Whisper default, which outputs English" — wrong since
the language fix; now "Auto uses the device's language", matching Settings.

## Update - Transcript quality: language forcing + hallucination cleaner + Ask AI v3 (2026-11-03)
User report on a 7-minute recording: Key Takeaways/title only reflected the
first topic, and Ask AI cited nonsense brackets ([~23], [key points],
[Action items]) with terse answers. Data-driven diagnosis from the meeting
JSON (simulator container): transcript 3,439 chars / 565 words for 7:15 min,
force-decoded AS ENGLISH with "(speaking in foreign language)" markers and a
tail of "the appropriate medication" x10 + "[ Silence ]" + "(footsteps)".
Three real problems, none of them the map-reduce (3,439 < 4,000 threshold —
F9 never even ran):

1. ROOT CAUSE — language forcing: MeetingSession.language is 'auto' by
   default, and _normalizeLanguage mapped 'auto' -> null, and the
   recognizer's BARE default transcribes into ENGLISH (flutter_edge_ai
   documented; empirically confirmed by the foreign-language markers).
   Spanish speech decoded with the English tokenizer = phonetic garble; the
   LLM could only extract semi-parseable material from the opening (clearer
   audio) -> title/keyPoints about the first topic only. The summary DID
   mention later topics (metabolism) — proof the pipeline saw the whole
   transcript; the INPUT was illegible, not truncated.
   Fix: 'auto' now resolves to the DEVICE language (Platform.localeName
   primary subtag); getActiveStt wrapped in try-on-ArgumentError falling
   back to the bare default for locales Whisper does not support. The
   'auto' picker entry is relabeled "Auto — device language" (the old
   label already warned "English output (Whisper default)" — the pill
   existed on the record screen all along, but the default betrayed the
   user).

2. Whisper hallucination cleaner (new core/ai/transcript_cleaner.dart):
   strips non-speech tags ([ Silence ], [Music], [BLANK_AUDIO],
   (footsteps), (speaking in foreign language), …) and collapses exact
   consecutive duplicate runs (sentences and comma fragments; runs of 3+
   collapse to their LAST copy — it carries the punctuation; runs of 2
   stay, protecting legitimate emphasis like "sí, sí"). Also strips a
   dangling function word at the very end ("…medication, the"). Wired in
   transcribeAudio right after the merge, BEFORE persistence — analysis,
   RAG chunks and chat all consume the cleaned text. Validated standalone
   against the user's REAL transcript as fixture: 3,439 -> 2,387 chars
   (1,052 junk removed, 30%), tags 0, medication loop 23 -> 2; 5/5
   synthetic regression cases (incl. protected double-repeats).

3. Ask AI v3 (answerQuestion): answers in the QUESTION's language (was the
   context's language — user decision); complete 2-4 sentence answers
   (direct answer + who/why/numbers from the excerpts) instead of
   "answer concisely"; citation rules rewritten — the old prompt used
   "[~23]" as a literal example and the model parroted the number
   (impossible minute 23 in a 7-minute meeting); now: copy the tag exactly
   from the excerpt, brackets ONLY for minute tags that appear in the
   excerpts, never words/labels/headings, never invent numbers, no match
   -> no brackets. buildContext now opens with "The meeting lasted about
   N minutes." so the model knows the valid minute range.

4. Analysis primacy guard (_analysisPrompt, direct + map-reduce fusion):
   "Cover the WHOLE meeting: the title, summary and keyPoints must
   reflect the beginning, the middle AND the end — do not focus only on
   the opening." Small models bias toward the opening even with clean
   input; belt and suspenders on top of the legible-transcript fix.

5. Settings selector: new "Transcription language" row opens the same
   picker model (kWhisperLanguages) as the record screen and persists the
   SAME preference (key promoted to shared
   whisper_languages.kRecordingLanguagePrefKey). Settings sets the
   default; the record-screen pill remains a per-recording override. The
   wipe dialog already listed the language among wiped preferences.

KNOWN LIMIT: already-recorded meetings keep their garbled transcripts — no
retroactive re-transcription (future feature if wanted).
NOTE: with a clean Spanish transcript, 7 min ≈ 5,500+ chars > 4,000 — the
F9 map-reduce will now actually run on the user's re-test.

## Update - Hotfix: recording timer showed "00:06:410" (2026-11-03)
User report: during the first recording the timer read 00:06:410 and the
last segment kept growing second by second without making sense. Root
cause — one character in recording_screen _formattedTime: the SECONDS field
used the HOUR modulus (`_seconds % 3600` instead of `% 60`), so seconds
never wrapped to 0-59; past the first minute the display showed raw
accumulated seconds (410 = 6 min 50 s elapsed). Minutes (`% 3600 ~/ 60`)
and hours (`~/ 3600`) were correct — only the seconds line was wrong, and
it was the sole occurrence of the pattern in lib/ (meeting_session's
durationLabel uses remainder(60) correctly, which is why meeting cards
always showed correct durations). The HH:MM:SS shape with leading "00:"
matches the active_recording mockup ("00:14:25") — kept as designed.
Fix: `final secs = _seconds % 60;`

## Update - Embedder on first-run screen + brand glyph in appbar (2026-11-03)
EmbeddingGemma 2 now appears on the FIRST model-download screen
(download_check_screen) — previously it was only discoverable in the Models
tab after entering the app. Design: it is a THIRD card marked optional that
installs via its OWN action button and NEVER gates the flow:
- allReady, the router redirect and AiManager.areAllModelsReady() stay
  LLM+STT-only (verified — the embedder was already excluded there)
- the overall progress bar / _totalMb exclude its 157 MB
- ModelDownloadCard gained a pendingLabel param ("Optional" instead of the
  default "Queued" — an optional model never queues for the main run)
- mutual exclusion: the main "Download Models" button waits while the
  embedder download is in flight (and vice versa) — but "Continue to App"
  always works once the required models are ready, even mid-embedder-install
- removal stays in the Models tab only (onboarding is install-only)

Home appbar branding: the generic Icons.mic in a solid box is now the actual
app-icon glyph on the icon's gradient (primary -> primaryContainer) — an
exact replica of the launcher mark. pubspec gained its first flutter:
assets: section declaring ONLY assets/icon/meeting_on_device_icon.png (the
other six icon PNGs are build-time inputs, not runtime assets). Image.asset
uses cacheWidth/Height 96 so the 1024px source decodes at @3x size instead
of burning ~4 MB of RAM.

Embedder version lineage — verified against HuggingFace/Google (was
suspicious: "Gemma 4 LLM but EmbeddingGemma 2?"): EmbeddingGemma's "2" is
the EMBEDDER generation (v1 = embeddinggemma-300m, 2025, on Gemma 3; v2 =
Oct 2026, built ON Gemma 4 — no EmbeddingGemma 3 exists). litert-community
ships three LiteRT-LM exports: 740m (full multimodal), text-vision-440m,
and text-270m — ours. text-270m is the correct one for text RAG; the
official announcement even notes EmbeddingGemma 2 shares Gemma 4's
tokenizer and is designed to run alongside it (our exact pairing).

## Update - App icon + splash screen (2026-11-03)
Icon art: generated with Gemini from the "Escudo + micro" prompt — a white
shield with the Intelligence Lilac accent. Technical review showed Gemini
returned ONLY the glyph (75% of pixels fully transparent, no background at
all — unusable for iOS, which rejects alpha and composites on black). The
glyph itself was sound, so the pipeline flattens it onto the brand gradient
(#004AC6 → #2563EB) instead of regenerating.

Assets (generated with a Pillow script, geometry self-calibrated by measuring
the glyph's farthest OPAQUE pixel — a shield's corners reach beyond its
mid-edges, bbox alone lies):
- icon_flat_1024.png: full-bleed RGB (iOS icon, App Store-safe)
- adaptive_fg_1024.png: glyph scaled to stay inside Android's guaranteed
  66dp circle (max opaque radius 307 ≤ 313px) + same art as the Android 13+
  themed/monochrome icon; adaptive_icon_foreground_inset: 0 (own geometry)
- adaptive_bg_1024.png: the gradient (image, not color)
- android12_icon_960.png: 960px with content inside the 640px circle
  (flutter_native_splash requires 960/640 when icon_background_color is set —
  NOT the 1152/768 no-background case)
- splash_icon_512.png: 4x density (renders at ~128pt), iOS-rounded corners
- macos_icon_1024.png: macOS does NOT mask icons — 824px rounded body
  (radius 186) over a transparent margin, per Apple's template

Splash: color #FAF8FF (AppColors.surface — invisible transition to the app's
first screen), icon-only (no branding text), no dark variants (app is
light-only). web: false — the app cannot run on web (dart:io downloads).

BUG FOUND & FIXED — AndroidManifest.xml was INVALID XML: the
<uses-permission> lines (RECORD_AUDIO, INTERNET, storage) sat AFTER
</manifest> (outside the root element). Never caught because the project
only builds iOS/macOS; it broke flutter_native_splash's XML parsing and
would have broken any future `flutter build apk`. Moved inside <manifest>.

Notes:
- flutter_native_splash's `remove` command does NOT restore the Flutter
  template (writes its own defaults); clean re-do = git checkout the
  touched files + rm its generated folders, then create once.
- The tool rewrites Info.plist wholesale (reindented) — the big diff is
  cosmetic; it only adds UIStatusBarHidden.
- iOS caches LaunchScreen aggressively: full uninstall + reinstall (sim
  reboot if needed) to SEE splash changes.
- Android adaptive/12 assets are generated but remain visually unverified
  (no Android build/test flow in this project).

## Update - Phase 7 (2026-10-28)
Implemented core functionality:
- MeetingStorage for local persistence
- AudioRecorderService using record package
- SttService with chunk processing (30s windows, 5s overlap)
- LlmService for meeting analysis and Q&A
- AiManager for model orchestration
- PermissionService for microphone permissions
- Added permission_handler dependency

## Update - Phase 8 (2026-10-28)
UI integration complete:
- RecordingScreen connected to AudioRecorderService with permissions
- HomeScreen connected to MeetingStorage via Riverpod
- ProcessingScreen saves completed meetings to storage
- MeetingDetailScreen loads real meeting data
- Providers enhanced with storage persistence

## Update - Phase 9 (2026-10-28)
Polish and permissions:
- Added Android permissions (RECORD_AUDIO, storage)
- Added iOS microphone usage description
- Code formatted and analyzed
- 10 info warnings remain (deprecated withOpacity - Flutter 3.32+ API change, non-blocking)

## Regla: Revisar diseño antes de cambios visuales
Antes de modificar CUALQUIER elemento visual (colores, layout, iconos, tipografía, espaciados, componentes):
1. Buscar el diseño correspondiente en `docs/design/old/<nombre_pantalla>/code.html` y `docs/design/old/<nombre_pantalla>/screen.png` (los mockups están ARCHIVADOS como referencia histórica — mantienen la coherencia visual del producto)
2. Comparar con la implementación actual
3. Indicar explícitamente qué archivo de diseño se ha revisado (ruta completa)
4. Si NO existe un diseño para ese elemento/componente concreto -> NO inventar iconos con variantes `FILL` complejas. Usar fallbacks con iconos Material estándar.
   - Para escudos/protección: `Icons.shield_outlined` o `Icons.security`
   - Para candados: `Icons.lock_outline`
   - Para verificado: `Icons.verified_user`
   - Si el diseño pide `MaterialSymbolsOutlined` con `FILL` y no está disponible en Flutter, usar la variante `outlined` equivalente o cambiar a un icono Material estándar.
5. Aplicar solo lo que exista en el diseño revisado. Si hay ambigüedad, preguntar antes de implementar.

## Update - Phase 10 (2026-10-28)
UI redesigned to match exact designs:
- Reviewed docs/design/old/privacy_onboarding/code.html and docs/design/old/meetings_dashboard/code.html
- Redesigned PrivacyInfoScreen with hero shield, gradients, guarantee cards, hardware notice, strict isolation badge
- Redesigned HomeScreen with header logo/badge, offline banner, search with filter, detailed meeting cards
- Created onboarding storage and provider
- Used Material icon fallbacks (shield_outlined, lock_outline, etc.) as per design review rule
