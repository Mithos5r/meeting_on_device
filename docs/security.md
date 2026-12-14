# Security posture

Status as of the public release (2026-12-14).

## Architecture and trust boundaries

`meeting_on_device` is a local-only Flutter application. It has **no backend,
no cloud services and no accounts**. Everything below runs on the device:

- Audio recording (microphone → WAV 16 kHz mono).
- Speech-to-text and LLM inference through LiteRT.
- Meeting storage (one JSON file per meeting in the app documents directory).
- Optional semantic search through a local embedder.

The only outbound traffic is the one-time HTTPS download of public model files
from Hugging Face (`huggingface.co` and its CDN). Custom model URLs entered in
the Models screen must be public HTTPS URLs; the app does not support private
repositories or tokens.

## Data at rest

| Data | Location | Protection |
|---|---|---|
| Meeting audio | App documents directory | OS app sandbox |
| Transcripts, notes, chat | `Documents/meetings/<id>.json` | OS app sandbox, atomic writes |
| Downloaded models | App documents directory | OS app sandbox |
| Preferences | `shared_preferences` | OS app sandbox |

No application-level encryption is implemented. Data protection relies on the
operating system sandbox and device encryption.

## Platform hardening

- Android: `android:allowBackup="false"` and
  `android:usesCleartextTraffic="false"` in `AndroidManifest.xml`.
- Android: only microphone, network and legacy storage permissions
  (`maxSdkVersion="32"`) are requested.
- iOS: microphone usage description is present; no App Transport Security
  exceptions are declared.
- macOS: App Sandbox enabled; only audio input and network client entitlements
  are granted in release builds. Debug builds additionally allow the network
  server needed by the Flutter debugger.
- Model downloads use HTTPS with manual redirect handling and content health
  checks (gzip and truncated-file detection).

## Cloud security rules and credentials

**Not applicable.** The project has no Firebase/Firestore, Supabase, FCM,
service accounts, API keys, keystores or CI secrets. There are therefore no
cloud rules to deploy and no credentials to rotate. This was verified before
publication with `gitleaks` over the full history and a manual audit of tracked
files (see `release-report.md`).

If a backend is added in the future, this document must be updated with its
rules, access model and rotation procedure.

## Known gaps / follow-ups

- Android `release` builds are signed with the debug keystore. Configure a
  private release keystore before distributing builds; never commit it.
- No app-level encryption for meeting data (considered out of scope for a
  local-only personal tool, but worth revisiting for shared devices).
- No automated dependency or secret scanning locally; GitHub secret scanning,
  push protection, Dependabot alerts and security updates are enabled on the
  public repository.
- `*.pem`, `*.key`, keystores, signing properties, `google-services.json`,
  `GoogleService-Info.plist` and `.env*` files are ignored by `.gitignore`.

## Reporting

See [`SECURITY.md`](../SECURITY.md). Use GitHub private vulnerability
reporting; do not open public issues for security problems.
