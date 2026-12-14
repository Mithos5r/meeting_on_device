# Plan de Acción — meeting_on_device

> Creado: 2026-11-02 · Estado: aprobado pendiente de implementación
> Contexto: el pipeline end-to-end funciona (grabar → Whisper → LLM → detalle)
> desde los commits `c15cce4` (descargas con redirects manuales + validación)
> y `9414052` (fix de la barra de Speaker Breakdown). Este plan organiza el
> siguiente bloque de trabajo a partir del feedback de primera uso real.

## Seguimiento de ejecución

| Fase | Estado |
|---|---|
| 1 — Bugs críticos | ✅ Completada y **verificada por el usuario** (2026-11-02) — 1.5 fix defensivo verificado |
| 2 — Idioma end-to-end | ✅ Completada + hotfix de contexto (2026-11-02) |
| 3 — Persistencia por reunión | ✅ Completada (2026-11-02) |
| 4 — Detalle (UX) | ✅ Completada (2026-11-02) |
| 5 — Grabación en vivo | ✅ Completada y **verificada por el usuario** (waveform real + notas; 2 hotfixes de sensibilidad) |
| 6 — Models a fondo | ✅ Completada + 2 rondas de hotfixes (2026-11-02) — swap STT tiny→base verificado por el usuario |
| 7 — Settings: borrar todo | ✅ Completada (2026-11-02) + hotfix del crash post-wipe |
| 8 — RAG para Ask AI | ✅ Completada (2026-11-03) — pendiente de prueba por el usuario |
| 9 — Análisis largo (map-reduce) | ✅ Completada (2026-11-03) — pendiente de prueba por el usuario |

**Fases 1–9 implementadas.** Las decisiones de las fases 8–9 quedaron
ejecutadas: retrieval híbrido (BM25 siempre + EmbeddingGemma opcional),
map-reduce para el análisis largo, y citas de minuto entre corchetes
`[23]` en el chat.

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

## FASE 2 — Idioma end-to-end — ✅ Completada (2026-11-02)

### 2.1 Prompt de análisis (`llm_service.dart`) — ✅
- JSON pedido ampliado con `"title"` (3-6 palabras) y
  `"speakers": [{"name", "role"}]`; instrucción de escribir **todo en el
  idioma del transcript** (solo las keys JSON en inglés).
- `MeetingAnalysis` + parser tolerante extendidos (title,
  `SpeakerRoleResult`; degradación elegante si faltan campos).

### 2.2 Chat (`answerQuestion`) — ✅
- Responde en el idioma del contexto de la reunión.

### 2.3 Título de la reunión generado por el LLM — ✅
- `processing_provider` usa `analysis.title`; fallback **"Meeting — Mon D,
  YYYY"** cuando el LLM no da título (transcript vacío / LLM caído), también
  para reuniones fallidas.

### 2.4 Whisper base como default (`whisper_model_config.dart`) — ✅
- Modelo: `litert-community/whisper-base/whisper_base_30s_f32.tflite`
  (290.082.636 B). Tokenizer: el de openai/whisper-tiny (vocab multilingüe
  compartido; el repo base no trae tokenizer.json).
- **Instalaciones existentes con tiny NO se re-descargan**:
  `installedModelFileName()` reconoce base O legacy tiny; `install()`
  self-healea el que esté instalado de verdad (in place, mismos records);
  solo instalaciones frescas descargan base. El swap deliberado llega con
  la Fase 6.
- Pantallas actualizadas a "Whisper Base / 290 MB" (Models, Download Check,
  tag del Home).

### 2.5 Selector de idioma en la grabación — ✅ (sin cambios)
- Ya existía y persiste; `auto` → English sigue etiquetado honesto.

### 2.6 Presupuestos de contexto (hotfix tras primera prueba) — ✅
- **Causa raíz de ambos fallos reportados**: Gemma E2B tiene **2048 tokens
  compartidos entre prompt y respuesta**. Con el transcript entero en el
  prompt, el modelo truncaba el JSON a mitad de `summary` (Key Takeaways
  mostraba JSON crudo) y el Q&A reventaba el prefill
  ("Prefill input length exceeds available state entries").
- **Fix**: `llm_service` clampa el transcript de análisis (4000 chars) y el
  contexto de Q&A (3500) con marcador de corte; el contexto de Q&A ahora se
  **compone** (summary + key points + action items primero, excerpt del
  transcript al final — el recorte cae en la cola del transcript);
  **salvage parser** que rescata por regex los campos completos de un JSON
  truncado (validado contra el output roto real del usuario).
- **Limitación conocida**: reuniones largas se analizan sobre su inicio
  (~5 min de habla); el transcript completo se guarda y es buscable. Ventanas
  mayores llegarán con modelos custom (Fase 6); map-reduce como mejora
  futura posible.

**Criterios de aceptación Fase 2**: grabar en español (idioma `es`
elegido) → título, resumen y roles en español; audio largo robusto con
base. *(Pendiente de probar por el usuario — su instalación actual sigue
con tiny hasta el swap de la Fase 6; el prompt/idioma sí aplica ya.)*

---

## FASE 3 — Persistencia por reunión — ✅ Completada (2026-11-02)

### 3.1 `MeetingStorage` → un JSON por reunión — ✅
- `Documents/meetings/<id>.json` por reunión; save/delete tocan un solo
  archivo; un archivo corrupto cuesta UNA reunión, no el historial.
- **Escrituras atómicas**: `<id>.json.tmp` + rename sobre el destino (el
  rename reemplaza atómicamente) — un crash a mitad de escritura jamás deja
  un JSON truncado donde había uno bueno.
- `loadMeetings()` ordena por `createdAt` desc (más nueva primero).
- **Migración one-time** en el primer load: el `meetings.json` legacy se
  importa a archivos por reunión (los existentes ganan) y se renombra a
  `meetings.json.bak` — nunca se vuelve a leer, queda como red de seguridad
  en disco. Si el legacy es ilegible, se deja y se reintenta en el próximo
  load.
- Código muerto eliminado: `saveMeetings(List)` y `getAudioDirectory()` no
  tenían llamadores.
- `shared_preferences` queda solo para preferencias (idioma, onboarding).

### 3.2 Modelo `MeetingSession` — ✅
- Añadido `notes: List<String>` (notas de grabación, Fase 5) con
  `fromJson`/`toJson`/`copyWith` tolerantes (ausente → vacío; los datos
  existentes siguen cargando).

**Criterios de aceptación Fase 3**: tras migrar, la lista carga ordenada;
borrar una reunión no reescribe las demás; los datos legacy aparecen.
*(Pendiente de probar por el usuario: al abrir la app tras el update, las
reuniones existentes deben seguir ahí — migradas a `Documents/meetings/`.)*

---

## FASE 4 — Detalle de la reunión (UX) — ✅ Completada (2026-11-02)

### 4.1 "Share Text" → "Share Summary" — ✅
- Label corregido (`meeting_detail_screen.dart`); comparte el summary como
  siempre.

### 4.2 Título al AppBar + edición — ✅
- Título fuera del body; en el AppBar, clicable (con lápiz) → **bottom
  sheet** de renombrado: TextField con límite 80, sanitizador de acentos,
  padding consciente del teclado; persiste vía `updateMeeting`.
- RecordingScreen: el row editable de título **desaparece** (el LLM pone
  el título; el usuario renombra desde el detalle). El pill de idioma se
  movió al AppBar (junto al de Offline). `_editTitle`/`_meetingTitle`
  eliminados; el título inicial de la sesión es un placeholder que el
  pipeline siempre sobreescribe.

### 4.3 Speaker Breakdown: roles y count — ✅
- El count ya estaba ("N Participants"). Cada tarjeta muestra ahora el
  **rol** asignado por el LLM (datos de la Fase 2, matching por nombre),
  bajo el nombre, en el idioma del transcript.

### 4.4 Chat input — ✅
- Micro decorativo eliminado; el badge izquierdo es un marcador de IA
  (`Icons.auto_awesome`, color primary).

### 4.5 Sección "Notes" en el tab Summary — ✅
- Nueva tarjeta entre Action Items y Speaker Breakdown con las notas como
  bullets; oculta si no hay (la Fase 5 las crea).

**Criterios de aceptación Fase 4**: el título se edita desde el appbar y
persiste; el pill dice Share Summary; sin micro en el chat; los roles se
ven en Speaker Breakdown. *(Pendiente de probar por el usuario — las notas
se verán al llegar la Fase 5.)*

---

## FASE 5 — Grabación en vivo — ✅ Completada (2026-11-02)

### 5.1 Waveform con las ondas reales — ✅
- `AudioRecorderService.loudnessStream()`: `onAmplitudeChanged` de record
  5.2.1 (dBFS) → normalizado 0..1 (~[-45, 0], infinito = silencio), cada
  160 ms — la pantalla no toca tipos del paquete.
- `AudioWaveformWidget` acepta `levels` (loudness real, newest last): con
  datos pinta **el sonido que se está oyendo** (sin jitter decorativo);
  barras alineadas a la derecha (la muestra más nueva en el borde derecho).
  Sin levels mantiene el jitter del mockup (colapsado al no animar). Mismo
  estilo visual (pill bars, paleta del diseño).
- Suscripción al arrancar el recorder de verdad; valores ignorados en
  pausa; buffer de 64; cancelación y limpieza en stop/reset/dispose.
- **Hotfix (2026-11-02)**: las barras se quedaban congeladas — la pantalla
  mutaba la lista in place y tanto `didUpdateWidget` como `shouldRepaint`
  comparan por identidad (los datos jamás se veían). Fix: la pantalla pasa
  una **lista nueva por rebuild** y el widget pinta la lista del caller
  directamente en modo live (contrato de lista fresca documentado).
- **Hotfix 2 (2026-11-02)**: sensibilidad — el mapeo fijo `[-45, 0]` dBFS
  asumía un nivel de entrada que el mic no alcanza hablando normal. Ahora
  `loudnessStream()` usa **ganancia adaptativa**: amplitud lineal
  normalizada contra un **pico reciente con decaimiento** (0.99/muestra ≈
  semivida 11 s) — buen contraste a cualquier nivel de entrada; suelo de
  pico a -40 dB para no amplificar el ruido de sala.

### 5.2 Notas durante la grabación — ✅
- Botón "Note" → **bottom sheet** con recuadro escribible por pulsación
  (autofocus, multilínea, sanitizador de acentos, padding teclado-aware);
  solo se guardan notas con contenido; el botón muestra contador
  ("Note · 2"); al parar, las notas viajan en `MeetingSession.notes` (las
  pinta la tarjeta Notes de la Fase 4).
- El toast "Timestamp pinned" y todo su mecanismo, eliminados — las notas
  no llevan timestamps por diseño.

**Criterios de aceptación Fase 5**: el waveform reacciona a la voz real
(habla alto/bajo y las barras lo reflejan); las notas escritas aparecen en
el detalle. *(Pendiente de probar por el usuario.)*

---

## FASE 6 — Models a fondo — ✅ Completada (2026-11-02)

### 6.1 Pantalla Models — ✅
- Rediseñada (sin mockup dedicado — lenguaje de diseño propio): secciones
  Speech-to-Text / Reasoning LLM, tarjetas por modelo con estado (chip
  "Active" / botón de acción / progreso / error inline).

### 6.2 Whisper: base default + tiny descargable con swap — ✅
- **Flujo swap** (verificado contra las APIs reales del paquete):
  `uninstallModel` va **por nombre** (seguro tras activar el nuevo; nunca
  borra archivos `fromFile` — los borramos nosotros); `uninstallStt` no
  tiene nombre y elimina el STT **activo** → en STT se desinstala el
  viejo **antes** de registrar el nuevo. `downloadHealthyFile` hace
  early-exit si el destino ya está en disco y sano → re-swaps
  instantáneos y recuperación de swaps interrumpidos sin re-descargar.
- SttService.swapTo / ModelService.swapTo implementan el flujo completo
  (descargar → validar → activar → desinstalar viejo → borrar archivo
  viejo). El tokenizer compartido solo se re-descarga si cambia su URL.
- Detección "on disk" en las tarjetas: switch instantáneo vs descarga.

### 6.3 Modelos custom por URL de HuggingFace — ✅
- Formularios en bottom sheet con **campos prellenados** con los modelos
  incluidos (LLM: URL `.litertlm`; STT: URL `.tflite` + tokenizer) y
  validación inline (https, huggingface.co, `resolve/main`, extensión).
  Solo repos públicos (sin token, decisión del usuario).
- **Alerta de convivencia** antes de TODO swap: los dos modelos coexisten
  en disco y memoria hasta que el nuevo se activa.
- `CustomLlmModel` (fileName derivado de la URL; params de ejecución del
  contenedor Gemma-family).

### 6.4 Persistencia y arranque — ✅
- `ModelPreferences` guarda la selección custom (URLs) y
  `applyAtStartup()` la restaura **antes** de cualquier check/instalación
  (main.dart) → los customs reciben el mismo self-heal de arranque que
  los defaults; `install()` de SttService converge al **target** activo
  (custom/base/tiny).

**Criterios de aceptación Fase 6**: puedo cambiar tiny↔base y poner un custom
por URL; el viejo se borra al activar el nuevo; al reiniciar, el custom se
valida y si está corrupto se repara. *(Pendiente de probar por el usuario.)*

### 6.5 Hotfixes tras primera prueba (2026-11-02)
- **Swap tiny→base verificado por el usuario** ✓. Nota de rendimiento: base
  es ~2× más lenta por chunk que tiny (290 MB f32 vs 151 MB) — trade-off
  esperado precisión/idioma; tiny sigue a un swap de distancia.
- **Overflow del chat**: tras varios turnos, "chosen prefill work group
  size exceeds available state entries" + "Task failed with state 7" — la
  sesión acumulaba historial sobre prompts completos hasta desbordar la
  ventana de 2048 tokens. Fix: `ModelService.freshChat()` — cada request
  (análisis y Q&A) va en sesión nueva y autocontenida;
  `AiManager.loadModels` ya no crea chat longevo.
- **Duración de grabación**: el timer no cancelaba un `Timer.periodic`
  previo (doble arranque = contador a doble velocidad) y `durationMs`
  salía del contador UI (que pierde ticks con la app sin foco). Fix:
  cancelación previa en `_startTimer` + `durationMs` calculado del WAV
  real (16 kHz mono 16-bit), contador solo de fallback.
- **Contador arrastrado entre grabaciones** (confirmado por el usuario:
  cronómetro en vivo disparatado, duración en processing correcta): la
  pantalla vive en la tab del shell, cuyo **estado persiste** — `_seconds`
  no se reseteaba tras una grabación completada (solo en el caso "stop
  sin grabar") → la siguiente grabación arrancaba el contador desde el
  total anterior; las **notas pendientes también se arrastraban** a la
  reunión siguiente. Fix: reset completo (`_seconds`, `_isPaused`,
  `_pendingNotes`) al arrancar cada grabación nueva.

---

## FASE 7 — Settings: borrar todo — ✅ Completada (2026-11-02)

- **`AppReset.wipeAll()`** (nuevo, `core/storage/app_reset.dart`), con orden
  que importa: cerrar handles vivos del LLM → desinstalar registros (LLM
  **por nombre** — activo aunque sea custom + default; STT vía
  `uninstallStt()` que siempre apunta al activo) → reset del estado
  in-memory de los servicios a defaults → borrar `Documents/{models,audio,
  meetings}` + el `meetings.json` legacy y su `.bak` (un wipe total es
  total) → `prefs.clear()` (idioma, onboarding, customs).
- Settings: nueva zona destructiva ("Delete all content") con **popup que
  detalla TODO el alcance** (reuniones/notas/transcripts, audios, modelos
  descargados — habrá que re-descargarlos —, preferencias) y advertencia
  de que la app vuelve al setup inicial y no hay deshacer.
- Tras confirmar: wipe → `ref.invalidate(meetingProvider)` (recarga desde
  almacenamiento vacío) → `resetOnboarding()` → `context.go(privacyInfo)`
  — el redirect del router ya fuerza el flujo de recién instalada
  (privacy → download-check) porque el flag quedó en false y los modelos
  ya no están.

**Criterios de aceptación Fase 7**: tras borrar todo, la app arranca en el
onboarding de descarga y el almacenamiento está limpio. *(Pendiente de
probar por el usuario.)*

### 7.1 Hotfix tras primera prueba (2026-11-02)
- El wipe funcionó (volvió al flujo de recién instalada) pero la app cayó
  en pantalla roja al montar Home: `LateInitializationError "_storage has
  already been initialized"`. Causa: `ref.invalidate(meetingProvider)`
  re-ejecuta `build()` sobre la **misma instancia** del notifier, y este
  tenía un `late final` asignado dentro de `build()` → la segunda
  asignación lanza y el provider queda en error.
- Fix: `late final` → `late` en MeetingNotifier y OnboardingNotifier
  (re-build safe; el resto de `late final` de la app son
  AnimationControllers de widgets con inicializador en declaración —
  patrón distinto y seguro), y el Settings recarga las reuniones de forma
  determinista (`await loadMeetings()`, estado vacío **antes** de navegar)
  en vez de invalidar el provider a mitad de flujo.

---

## FASE 8 — RAG para Ask AI (retrieval híbrido) — ✅ Completada (2026-11-03)

**Por qué**: Gemma E2B tiene 2048 tokens de contexto — en reuniones largas
el Q&A solo veía "el principio" y no encontraba nada del minuto 40.
**Decisión**: retrieval híbrido por fases — BM25 para todos (cero
descargas) + embedder semántico opcional (157 MB) para quien lo instale.
Respuestas con minuto entre corchetes `[23]`.

### 8.1 `TranscriptIndex` (BM25, Dart puro)
- Chunkización por frases (~50 palabras, solape 1 frase); cada chunk
  conoce su posición proporcional → **minuto aproximado** contra la
  duración real del audio.
- Scoring BM25 (ES/EN, stopwords mínimas); ranking top-K.
- Evidencia de API: `flutter_edge_ai` 2.5.5 trae runtime completo de
  embedders (`installEmbedder().modelFromFile()`, `getActiveEmbedder()`,
  `embed(EmbeddingInput.text(...), taskType:)`, `uninstallEmbedder()`),
  con `TaskType.retrievalQuery/retrievalDocument` — los prefijos oficiales
  de embeddinggemma-2.

### 8.2 `EmbedderService` (EmbeddingGemma 2, opcional)
- Modelo: `litert-community/embeddinggemma-2-text-270m-litert-lm`
  (`.litertlm`, 164.626.432 B ≈ 157 MB, público, un solo archivo — mismo
  formato que el LLM → misma infra de descarga/health-check/`fromFile`).
- **Aditivo**: convive con STT/LLM; install/uninstall propios (no swap).
- Carga por uso y cierre (como el STT — sin RAM permanente). Nota técnica:
  el paquete documenta que el delegate GPU int4 puede dar vectores-zero →
  validar y forzar CPU si ocurre.

### 8.3 Retrieval híbrido + prompt Q&A v2
- Con embedder: coseno + BM25 fusionados (reciprocal rank fusion); sin
  embedder: BM25 solo. Índices cacheados en memoria por reunión/sesión
  (el semántico se calcula perezoso en el primer Q&A).
- Contexto del chat: summary + key points + action items + **top-K chunks
  relevantes a ESA pregunta** con tag de minuto `[~23]`; clamp de
  seguridad intacto.
- El prompt exige citar minutos entre corchetes en las respuestas; el
  callout "Local Vector Search" del chat pasa de decorativo a real
  (Semantic vs Lexical).

### 8.4 Models: sección SEARCH
- Tarjeta EmbeddingGemma 2 (157 MB) con install/uninstall (descarga con
  confirmación; no hay convivencia de modelos del mismo tipo — es aditivo).

### 8.5 Ritual: format/analyze/builds/commit + docs. — ✅

**Notas de implementación (2026-11-03)**: BM25 validado con transcript
sintético (preguntas temáticas caen en el minuto correcto; off-topic → 0 →
fallback). El test destapó un fix de diseño: la capa semántica corre
**aunque el ranking léxico esté vacío** — una pregunta paráfraseada o
cross-language no comparte keywords con el transcript, que es exactamente
lo que el search semántico resuelve (el primer corte hacía early-return y
nunca llegaba al embedder).

**Criterios de aceptación Fase 8**: preguntar por algo dicho en el minuto
40 de una reunión larga y que el chat lo encuentre y cite `[~40]`; sin
embedder instalado el Q&A también mejora (léxico). *(Pendiente de probar
por el usuario.)*

## FASE 9 — Análisis de reuniones largas (map-reduce) — ✅ Completada (2026-11-03)

- Hoy el análisis solo ve los primeros ~5 min (clamp de 4000 chars).
- Fix: transcript largo → **tramos de ~4000 chars** (cortes en límite de
  frase, solape) → resumen parcial por tramo (bullet points cortos, mismo
  idioma) → **fusión final** de todos los parciales en el JSON completo.
- Cada llamada cabe en 2048 tokens; transcritos cortos siguen con el
  análisis directo (sin cambio). freshChat por llamada (ya existe).
- Límite documentado: con ~12 tramos (≈1 h) la fusión va justa — bullets
  breves + clamp de seguridad; compresión jerárquica como mejora futura.

**Criterios de aceptación Fase 9**: una reunión de >10 min produce un
análisis que refleja TODA la reunión (título/resumen/action items de
cualquier tramo), no solo su inicio. *(Pendiente de probar por el
usuario.)*

## Orden de ejecución

**1 → 2 → 3 → 4 → 5 → 6 → 7** (la 3 antes que 4/5 porque notas y título
tocan el modelo de datos). Cada fase = commits atómicos siguiendo docs/agents.md:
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
- ~~App icons y splash screen.~~ ✅ Completado (2026-11-03): icono (escudo +
  micro de Gemini) aplanado sobre degradado `#004AC6→#2563EB`, splash
  `#FAF8FF` (icon-only, 4x), macOS con esquinas propias, Android adaptive
  calibrado al círculo 66dp + themed icon. Via `flutter_launcher_icons` +
  `flutter_native_splash` (ver docs/agents.md — incl. fix del AndroidManifest
  inválido que esto destapó). Pendiente: verificación visual del usuario.
- Research: whisper base int8 (~74 MB) en otros repos HF; evaluar más LLMs.
- Tilde duplicada: pendiente verificar si es solo artefacto del simulador.
