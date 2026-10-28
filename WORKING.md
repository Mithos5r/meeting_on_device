# Working Guidelines

## Project Context
Local AI Meeting App - Flutter app for 100% offline meeting recording, transcription, and AI processing.

## Development Principles
1. **Local-first**: All processing must happen on-device, no network calls for transcription/summarization
2. **Follow the design system**: Use tokens from `lib/src/ui/theme/` consistently
3. **Clean Architecture**: Follow the structure specified in docs/resume.md
4. **Code quality**: Always format and analyze after changes
5. **Incremental commits**: Commit after each logical unit of work
6. **Documentation**: Keep this file and TODO.md updated

## Workflow
1. Read relevant docs and existing code before starting
2. Plan the implementation
3. Make changes
4. Run `dart format .`
5. Run `flutter analyze`
6. Fix any issues
7. Commit with descriptive message
8. Update TODO.md and WORKING.md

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
- Components: See docs/design/design_desc.md
- Full structure: See docs/resume.md

## Notes
- Add notes here as we encounter issues or learn things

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
1. Buscar el diseño correspondiente en `docs/design/<nombre_pantalla>/code.html` y `docs/design/<nombre_pantalla>/screen.png`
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
- Reviewed docs/design/privacy_onboarding/code.html and docs/design/meetings_dashboard/code.html
- Redesigned PrivacyInfoScreen with hero shield, gradients, guarantee cards, hardware notice, strict isolation badge
- Redesigned HomeScreen with header logo/badge, offline banner, search with filter, detailed meeting cards
- Created onboarding storage and provider
- Used Material icon fallbacks (shield_outlined, lock_outline, etc.) as per design review rule
