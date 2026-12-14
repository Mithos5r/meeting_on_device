# Documentation

This directory contains the project's internal documentation. The public
entry point is the [root README](../README.md).

| Document | Contents |
|---|---|
| [context.md](context.md) | Internal project status dashboard and feature notes |
| [architecture.md](architecture.md) | Original project definition, architecture and package spec |
| [agents.md](agents.md) | Development guidelines and chronological technical log |
| [security.md](security.md) | Security posture, platform hardening and open items |
| [release-report.md](release-report.md) | Public-release report: cleanup, history rewrite and verification |
| [planning/plan.md](planning/plan.md) | Original implementation plan |
| [planning/action-plan.md](planning/action-plan.md) | Phased action plan and user feedback |
| [planning/todo.md](planning/todo.md) | Task checklist |
| [design/DESIGN.md](design/DESIGN.md) | Design system tokens and component rules |
| [design/old/](design/old/) | Archived canonical mockups (`code.html` + `screen.png`) |

## Conventions

- Internal documents may be written in Spanish; public-facing files
  (`README.md`, `SECURITY.md`, `LICENSE`) are in English.
- Mockups under `design/old/` are the canonical visual reference. When prose
  and mockups disagree, the mockups win.
- Never commit credentials, local configuration or generated build artifacts.
- Lockfiles (`*.lock`, including `pubspec.lock`) and generated code
  (`*.g.dart`, Flutter plugin registrants) are not tracked. Run
  `flutter pub get` to regenerate them locally.
