# meeting_on_device

A fully local, offline AI meeting assistant built with Flutter. Record a
meeting, transcribe it on-device with Whisper, analyze it with a local LLM
(Gemma), and ask follow-up questions over the transcript — no cloud APIs, no
accounts, and no audio ever leaves your device.

## Highlights

- **On-device speech-to-text** — Whisper (tiny/base) running through LiteRT,
  with 30 s chunks and 5 s overlap to avoid losing phrases at boundaries.
- **On-device analysis** — Gemma E2B produces title, summary, key takeaways,
  action items and speaker roles from the transcript.
- **Local RAG Q&A** — hybrid BM25 + optional EmbeddingGemma 2 retrieval,
  fused with reciprocal rank fusion, with minute citations.
- **Long meetings** — map-reduce analysis keeps every part of the recording
  inside the model's 2048-token context window.
- **Private by design** — no telemetry, no analytics and no backend. The only
  network traffic is the one-time download of public models from Hugging Face.
- **Local storage** — one JSON file per meeting, written atomically.

## Pipeline

```
microphone ──► WAV 16 kHz mono ──► 30 s chunks (5 s overlap)
                                        │
                                        ▼
                              Whisper (LiteRT, on-device)
                                        │
                                        ▼
                         transcript cleaner + persistence
                                        │
                                        ▼
                    Gemma E2B analysis (map-reduce if long)
                                        │
                         ┌──────────────┴──────────────┐
                         ▼                             ▼
                meeting detail / export        RAG Q&A (BM25 +
                                               optional embeddings)
```

## Requirements

| Platform | Requirements |
|---|---|
| Flutter | Stable channel with Dart `>= 3.13.4` |
| macOS | macOS 14+ and Xcode |
| iOS | iOS 15+ and Xcode |
| Android | Android SDK with `minSdk 30` (required by the LiteRT speech runtime) |
| Web | Not supported (`dart:io` is used for downloads and storage) |

No API keys, `.env` files or cloud services are required.

## Getting started

```bash
flutter pub get

# macOS desktop
flutter run -d macos

# iOS simulator / device
flutter run -d <device-id>

# Android
flutter build apk
```

On first launch the app downloads its models from public Hugging Face
repositories and stores them in the app documents directory:

| Model | Size | Required |
|---|---|---|
| Gemma E2B (`litert-community`) | ~2.6 GB | Yes |
| Whisper base (`litert-community`) | ~290 MB | Yes |
| EmbeddingGemma 2 text-270m (optional, semantic search) | ~157 MB | No |

Model URLs live in `lib/src/core/model/`. The in-app **Models** screen also
accepts custom public HTTPS model URLs; private repositories/tokens are not
supported by design.

## Project structure

```
lib/
  src/core/ai/        STT, LLM, embedder, retrieval, transcript cleaning
  src/core/audio/     recorder, chunking, WAV utilities
  src/core/downloads/ HTTP model downloads with resume and stall guard
  src/core/model/     model configs and preferences
  src/core/storage/   per-meeting JSON storage and reset
  src/features/       onboarding, recording, processing, detail, models
  src/ui/             design tokens and reusable components
docs/
  architecture.md     original project and architecture specification
  design/             design system and archived mockups
  planning/           implementation plan, action plan and TODO
  agents.md           development guidelines and technical log
  context.md          internal project status dashboard
```

## Privacy and security

Meeting audio, transcripts and notes stay in the app's sandbox. The app makes
no analytics or telemetry calls, and Android blocks cleartext traffic and
backups of app data.

To report a vulnerability, follow [`SECURITY.md`](SECURITY.md). Do not open a
public issue for security problems.

## License

Released under the [MIT License](LICENSE).
