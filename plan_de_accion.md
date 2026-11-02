# Plan de Acción — meeting_on_device

> Creado: 2026-11-02 · Estado: aprobado pendiente de implementación
> Contexto: el pipeline end-to-end funciona (grabar → Whisper → LLM → detalle)
> desde los commits `c15cce4` (descargas con redirects manuales + validación)
> y `9414052` (fix de la barra de Speaker Breakdown). Este plan organiza el
> siguiente bloque de trabajo a partir del feedback de primera uso real.

## Seguimiento de ejecución

| Fase | Estado |
|---|---|
| 1 — Bugs críticos | ✅ Completada y **verificada por el usuario** (2026-11-02) — 1.5 fix defensivo aplicado, pendiente de re-verificación |
| 2 — Idioma end-to-end | Pendiente |
| 3 — Persistencia por reunión | Pendiente |
| 4 — Detalle (UX) | Pendiente |
| 5 — Grabación en vivo | Pendiente |
| 6 — Models a fondo | Pendiente |
| 7 — Settings: borrar todo | Pendiente |

---

## Decisiones ya tomadas (con el usuario)

| Tema | Decisión |
|---|---|
| Persistencia de reuniones | **Un JSON por reunión** en `Documents/meetings/<id>.json` (sin dependencias nuevas) |
| Whisper por defecto (instalaciones nuevas) | **Whisper base f32 (290 MB)** multilingüe; tiny pasa a ser opción descargable |
| Idioma del contenido generado (título, resumen, roles, chat) | **El mismo idioma del transcript**; labels fijos de UI siguen en inglés (diseño) |
| Borrar todo (Settings) | **Reset total**: reuniones + audios + modelos + preferencias → volver a onboarding |
| Notas de grabación | Se muestran en **sección "Notes" del tab Summary** del detalle, sin timestamps |
| Modelos custom por URL | **Solo archivos públicos, sin HF token** en v1 (estilo litert-community) |

---

## FASE 1 — Bugs críticos (hacer primero) — ✅ Completada (2026-11-02)

### 1.1 La segunda grabación no procesa — ✅
- **Síntoma**: la primera grabación funciona; la segunda llega a la pantalla de
  procesamiento con los datos de la anterior y no procesa nada.
- **Root cause (verificado en código)**: `processing_provider.dart:63` —
  `if (state.currentStep > 0) return; // already running`. Tras la primera
  corrida, `_discard()` deja `currentStep: 5, finished: true` → la segunda
  llamada a `run()` sale inmediatamente sin procesar y la pantalla muestra el
  estado viejo.
- **Fix aplicado**: campo `running` real en `ProcessingState` (guard contra
  doble-run concurrente) + **reset completo del estado** al inicio de cada
  `run()` (`const ProcessingState(running: true)`); `_discard()` deja
  `running: false`.

### 1.2 Home: reuniones ordenadas de más nueva a más vieja — ✅
- **Root cause**: `meeting_storage.dart` guarda con `meetings.add(...)` (al
  final del array) → al cargar, más vieja primero. En memoria `addMeeting`
  ya hace `[meeting, ...state]`, así que el bug aparecía al relanzar la app
  (o al recargar desde disco).
- **Fix aplicado**: `loadMeetings()` ordena por `createdAt` desc. (La Fase 3
  mantiene este orden por diseño en el storage por-reunión.)

### 1.3 Home: debounce en el buscador — ✅
- **Root cause**: `home_screen.dart:288` — `onChanged → setState` directo
  (filtrado + scan de transcripts completos en cada tecla).
- **Fix aplicado**: `Timer` de 300 ms (cancela el pendiente en cada cambio y
  en `dispose`).

### 1.4 Chips de tab ("Summary & minutes" / "Ask AI") se ponen grises al pulsar — ✅
- **Root cause real**: no era ripple — el `AnimatedContainer` de 150 ms del
  segmento hace un cross-fade donde **ambos** segments quedan sin seleccionar
  durante la transición ("flash gris") antes de asentarse.
- **Fix aplicado**: cambio de color instantáneo (`Container` sin animación).

### 1.5 Tilde duplicada en el chat ("´ó") — 🔧 fix defensivo aplicado
- **Síntoma**: al escribir "ó" en el Ask AI aparece "´ó".
- **Evidencia del usuario**: persiste tras la Fase 1, ocurre SOLO en ese
  TextField y no en otras apps Flutter suyas → no es solo el artefacto del
  simulador.
- **Fix aplicado**: `DeadKeySanitizingFormatter` (ui/components) — un
  `TextInputFormatter` que elimina el acento suelto (spacing acute/grave/
  diaeresis/circumflex/tilde) cuando va **inmediatamente antes de una letra**
  ("´ó" → "ó"). Quirúrgico e inofensivo en hardware/teclado correcto (no-op),
  aplicado a los tres campos de texto: chat Ask AI, buscador Home y edición
  de título.
- **Pendiente**: re-verificación del usuario (¿"ó" sale limpio?). Si con el
  teclado en pantalla del simulador NO pasaba, la causa de fondo es el
  puente sim+teclado físico; el formatter la enmascara en cualquier caso.

**Criterios de aceptación Fase 1**: grabar dos veces seguidas procesa ambas;
la reunión más nueva arriba; el buscador no filtra en cada tecla; los tabs
cambian sin flash gris. *(Pendientes de probar por el usuario en la app)*

---

## FASE 2 — Idioma end-to-end

### 2.1 Prompt de análisis (`llm_service.dart`)
- Añadir al JSON pedido: `"title"` (título corto de la reunión) y
  `"speakers": [{"name": "...", "role": "..."}]` (rol de cada uno en la
  conversación, p.ej. "moderó", "presentó la roadmap").
- Añadir instrucción: **todo el contenido generado en el mismo idioma que la
  transcripción** (title, summary, keyPoints, actionItems, roles, nombres).
- Extender `MeetingAnalysis` + parser tolerante con los campos nuevos
  (title, speakers con role — degradar a "Speaker N" si falta).

### 2.2 Chat (`answerQuestion`)
- Misma instrucción de idioma: responder en el idioma del contexto/transcript.

### 2.3 Título de la reunión generado por el LLM
- `processing_provider`: al completar, usar `analysis.title` (fallback:
  "Meeting — <fecha>" si el LLM no devuelve título o el transcript está vacío).

### 2.4 Whisper base como default (`whisper_model_config.dart`)
- URL modelo: `litert-community/whisper-base/resolve/main/whisper_base_30s_f32.tflite`
  (290.082.636 bytes, verificado con HEAD). El repo **no trae tokenizer.json**
  (404 verificado): se usa el mismo de hoy (`openai/whisper-tiny` tokenizer) —
  el vocabulario multilingüe de Whisper es compartido por tiny/base/small.
- **Instalaciones existentes (ya con tiny descargado) NO se re-descargan
  automáticamente**: el swap a base se hace desde la pantalla Models (Fase 6).
- Mantiene el TODO abierto de buscar whisper base int8 (~74 MB) en otros repos.

### 2.5 Selector de idioma en la grabación
- Ya existe y persiste; su default `auto` transcribe a inglés (etiquetado
  honesto — NO cambiar sin detección real). Con base + idioma explícito (`es`)
  el transcript sale en español y todo el análisis le sigue.

**Criterios de aceptación Fase 2**: grabar en español (idioma `es` elegido) →
título, resumen, roles y chat en español; audio largo robusto con base.

---

## FASE 3 — Persistencia por reunión

### 3.1 `MeetingStorage` → un JSON por reunión
- `Documents/meetings/<id>.json`; `loadMeetings()` lee el directorio y ordena
  por `createdAt` desc; save/delete tocan un solo archivo.
- **Migración**: si existe el `meetings.json` legacy → importarlo a archivos
  por reunión y renombrarlo a `meetings.json.bak` (una sola vez, idempotente).
- `shared_preferences` queda solo para preferencias (idioma, onboarding,
  config de modelos custom).

### 3.2 Modelo `MeetingSession`
- Añadir `notes: List<String>` (notas de grabación, Fase 5) — con `fromJson`/
  `toJson` y defaults compatibles con datos existentes.

**Criterios de aceptación Fase 3**: tras migrar, la lista carga ordenada;
borrar una reunión no reescribe las demás; los datos legacy aparecen.

---

## FASE 4 — Detalle de la reunión (UX)

### 4.1 "Share Text" → "Share Summary" (`meeting_detail_screen.dart:370`)
- Solo renombrar el label (comparte el summary, comportamiento igual).

### 4.2 Título al AppBar + edición
- Quitar el título del body (líneas ~221-226; badge y metadata se quedan).
- AppBar con el título + botón de editar → **bottom sheet** con TextField →
  `updateMeeting` + persistir. Límite razonable de longitud.
- Quitar la edición de título de la RecordingScreen (el row editable
  desaparece; el título real lo genera el LLM y es editable solo en detalle).

### 4.3 Speaker Breakdown: roles y count
- El count ya sale ("N Participants"). Añadir el **rol** de cada speaker
  (campo nuevo del LLM) en las tarjetas de cada participante, bajo el nombre.
- Contenido en el idioma del transcript (viene del prompt de la Fase 2).

### 4.4 Chat input
- Quitar el botón decorativo de micro (`meeting_detail_screen.dart:1009-1021`).
- El contenedor izquierdo pasa a llevar un **icono de IA** (Material estándar:
  `Icons.auto_awesome` o `Icons.psychology` — regla de fallbacks de iconos).

### 4.5 Sección "Notes" en el tab Summary
- Nueva tarjeta (mismo estilo de card) bajo Action Items con la lista de notas
  tal cual se escribieron; se oculta si no hay notas.

**Criterios de aceptación Fase 4**: el título se edita desde el appbar y
persiste; los pills dicen Share Summary; sin botón de micro en el chat; las
notas se ven en el detalle.

---

## FASE 5 — Grabación en vivo

### 5.1 Waveform con las ondas reales
- `record` 5.2.1 expone `onAmplitudeChanged(Duration interval)` →
  `Stream<Amplitude>` (dBFS). `AudioRecorderService` lo expone (intervalo
  ~150-200 ms) y `AudioWaveformWidget` pinta un buffer circular de amplitudes
  reales (mapear dBFS aprox [-45..0] → altura de barra), manteniendo el estilo
  visual del mockup archivado (`docs/design/old/active_recording/code.html`).

### 5.2 Notas durante la grabación
- Botón "Note" → **bottom sheet con TextField**; cada pulsación abre un
  recuadro nuevo; la nota se guarda solo si tiene contenido (lista en memoria
  de la pantalla).
- Al parar, las notas se adjuntan a `MeetingSession.notes`.
- Quitar el toast "Timestamp pinned" / `_pinNote` (las notas no llevan tiempo).

**Criterios de aceptación Fase 5**: el waveform reacciona a la voz real;
las notas escritas aparecen en el detalle.

---

## FASE 6 — Models a fondo

### 6.1 Rediseño de la pantalla Models
- Fuente visual (archivada): `docs/design/old/model_download_check/code.html`.
  Tarjetas por
  modelo con estado (activo / descargado / disponible), tamaño, idiomas.

### 6.2 Whisper: base por defecto + tiny como opción descargable
- Instalaciones nuevas descargan **base 290 MB** (Fase 2.4).
- Tarjeta "Whisper Tiny — 151 MB" descargable desde Models.
- **Flujo swap** (aplica a cualquier cambio de modelo): descargar el nuevo a
  archivo nuevo → health-check (`downloadHealthyFile`) → instalar/activar
  (`fromFile`) → **desinstalar el viejo** (`FlutterEdgeAi.uninstallStt()`) y
  borrar sus archivos. Alerta previa: convivencia temporal de dos modelos.

### 6.3 Modelos custom por URL de HuggingFace
- Formulario (bottom sheet) con **campos prellenados al máximo**:
  - LLM: URL del `.litertlm` (requerido), nombre (default = filename).
  - STT: URL del `.tflite` (requerido) + URL del `tokenizer.json` (requerido),
    nombre (default = filename).
- Validación: HTTPS, host huggingface.co, path `resolve/main/...`, extensión
  correcta. Solo públicos (sin token, decisión tomada).
- Mismo flujo swap que 6.2 + **popup de alerta de memoria** antes de empezar:
  "hasta el final de la descarga convivirán dos modelos en memoria/disco".

### 6.4 Persistencia y arranque
- Guardar la config del modelo activo (default o custom: URLs + nombre) en
  shared_preferences.
- Al iniciar la app: health-check de los customs igual que los defaults
  (`isHealthy*` sobre sus archivos; si fallan → re-descargar in-place o
  fallback al default).

**Criterios de aceptación Fase 6**: puedo cambiar tiny↔base y poner un custom
por URL; el viejo se borra al activar el nuevo; al reiniciar, el custom se
valida y si está corrupto se repara.

---

## FASE 7 — Settings: borrar todo

- Botón "Delete all content" con **popup que detalla el alcance**: reuniones,
  notas, audios grabados, modelos LLM y STT descargados (defaults y customs),
  preferencias (idioma, onboarding).
- Al confirmar: `FlutterEdgeAi.uninstallModel()` + `uninstallStt()`, borrar
  `Documents/{meetings,audio,models}`, `prefs.clear()`, y **navegar a la
  pantalla inicial de onboarding** (reset completo del router, como recién
  instalada).

**Criterios de aceptación Fase 7**: tras borrar todo, la app arranca en el
onboarding de descarga y el almacenamiento está limpio.

---

## Orden de ejecución

**1 → 2 → 3 → 4 → 5 → 6 → 7** (la 3 antes que 4/5 porque notas y título
tocan el modelo de datos). Cada fase = commits atómicos siguiendo WORKING.md:
`dart format` + `flutter analyze` + build iOS simulator + build macOS.

## Reglas de trabajo (vigentes)

- Fuente visual de referencia (archivada): `docs/design/old/<screen>/code.html`
  (revisar antes de
  tocar cualquier elemento visual; fallbacks de iconos Material estándar, sin
  variantes FILL).
- Sin live transcript preview durante la grabación (decisión permanente).
- Todo 100% local/offline; modelos solo se descargan una vez.

## Fuera de alcance / seguimiento

- Reportar upstream: background_downloader #529 + taskIds deterministas; y el
  bug del SDK de Dart (Accept-Encoding/Range de usuario no reenviados en
  redirects).
- App icons y splash screen.
- Research: whisper base int8 (~74 MB) en otros repos HF; evaluar más LLMs.
- Tilde duplicada: pendiente verificar si es solo artefacto del simulador.
