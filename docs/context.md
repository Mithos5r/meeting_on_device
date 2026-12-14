# meeting_on_device — Contexto interno del proyecto

> Documento interno de contexto y estado del proyecto, movido desde el antiguo
> `README.md`. Para la presentación pública del proyecto, consulta el
> [`README.md`](../README.md) de la raíz.

Asistente de reuniones **100% local y offline** (Flutter): graba → transcribe con Whisper on-device → analiza con un LLM local (Gemma) → historial + Q&A con RAG. Nada sale del dispositivo; los modelos se descargan una vez.

---

# Estado del proyecto (dashboard de contexto — no re-leer los docs)

Última actualización del resumen: 2026-11-03

## Qué es
Asistente de reuniones **100% local y offline** (Flutter). Pipeline:
grabación → Whisper STT on-device → análisis LLM local (Gemma E2B) →
historial + Q&A con RAG. Nada sale del dispositivo; los modelos se
descargan una vez. Diseño "Private Ambient Intelligence" (Inter, azules
#004AC6/#2563EB, lila #6b38d4, verde privacidad #10B981, superficie #FAF8FF).
Plataformas en uso real: iOS simulador + macOS. Android compila a futuro
(manifest reparado), web NO soportada (dart:io).

## Estado: fases 1–9 de docs/planning/action-plan.md COMPLETADAS
1. Bugs críticos (doble-run, orden meetings, debounce, tabs, dead-keys) ✅ verificado
2. Idioma end-to-end (LLM responde en idioma del transcript; título LLM;
   'auto' = idioma del device; budgets de 2048 tokens con clamp + salvage parser) ✅
3. Persistencia: un JSON por reunión en Documents/meetings/<id>.json,
   escritura atómica (.tmp+rename), migración one-time del legacy ✅
4. Detalle UX: título en AppBar editable, Share Summary, roles en Speaker
   Breakdown, tarjeta Notes, badge IA en chat ✅
5. Grabación en vivo: waveform REAL (record onAmplitudeChanged + ganancia
   adaptativa con decaimiento), notas sin timestamps ✅ verificado
6. Models: pantalla STT/LLM/SEARCH, swap con convivencia (uninstall viejo
   tras activar nuevo), modelos custom por URL pública de HF (sin token) ✅
7. Settings "Delete all content": wipe total → re-onboarding (AppReset.wipeAll) ✅
8. RAG Ask AI: híbrido BM25 (Dart puro, chunks ~50 palabras → minuto [~23])
   + EmbeddingGemma 2 opcional (aditivo, no swap); RRF (reciprocal rank fusion) ✅ pend. prueba
9. Map-reduce para reuniones largas: tramos ~4000 chars → resúmenes parciales
   → fusión final ✅ pend. prueba

También completado (2026-11-03): app icon (escudo + micro de Gemini sobre
degradado #004AC6→#2563EB) y splash screen (#FAF8FF, icon-only) vía
`flutter_launcher_icons` + `flutter_native_splash`.

## Features en detalle

Material de fondo para publicación (Medium / LinkedIn) y para onboarding rápido. Cada feature: qué hace, cómo lo hace y por qué es interesante.

### 1. Reuniones transcritas 100% en el dispositivo
- **Qué hace**: grabas una reunión y obtienes el transcript sin que el audio salga del teléfono. Cero APIs en la nube, cero costes por minuto, funciona sin cobertura.
- **Cómo**: micrófono con `record` (WAV 16 kHz mono 16-bit) → chunks PCM de 30 s con solape de 5 s → Whisper compilado por LiteRT (`flutter_edge_ai_speech`) → fusión consciente del overlap para no perder frases en las fronteras.
- **Lo interesante**: no hay servidor que pueda caerse ni filtrar nada. El solape 30s/5s es la protección clásica contra la pérdida de contexto al trocear el audio.

### 2. Input de idioma honesto (end-to-end)
- **Qué hace**: eliges el idioma de la reunión (o "Auto" = idioma del device) y TODO lo generado —título, resumen, roles, respuestas del chat— sale en ese idioma.
- **Cómo**: el idioma se fuerza en el reconocedor Whisper (`whisper_languages` + `Platform.localeName` para 'auto'); el prompt del LLM exige escribir en el idioma del transcript (solo las keys JSON quedan en inglés).
- **Lo interesante**: "Auto" originalmente transcribía todo a inglés (era el default "bare" de Whisper) y el resultado era español fonetizado ilegible. La lección: el fix no estaba en el prompt del LLM sino en la ENTRADA del STT — ningún prompt puede arreglar un transcript corrupto.

### 3. Del audio al acta estructurada con una inferencia local
- **Qué hace**: del transcript salen, en un solo paso: título de 3–6 palabras, resumen, key takeaways, action items (con dueño cuando el habla lo permite) y speakers con su rol conversacional ("quien propuso", "quien se opuso").
- **Cómo**: `flutter_edge_ai_litertlm` corriendo Gemma E2B local; prompt de JSON estricto sobre el resultado + parser tolerante + "salvage parser" por regex que rescata los campos completos de un JSON truncado.
- **Lo interesante**: Gemma E2B tiene 2048 tokens compartidos entre prompt y respuesta. Todo el prompt engineering de la app vive bajo ese presupuesto (clamps con marcador de corte, contexto del chat compuesto con lo más señalado primero). Los fallos del modelo no rompen la app: degradan con elegancia.

### 4. Reuniones largas: map-reduce
- **Qué hace**: reuniones de 30+ minutos se analizan de principio a fin, no solo su apertura (el límite natural del análisis directo).
- **Cómo**: el transcript largo se trocea en tramos de ~4000 chars cortados en límite de frase → una llamada LLM por tramo produce 3–5 bullets (decisiones, action items, datos duros) → una llamada final fusiona los parciales en el JSON completo. Transcripts cortos siguen el camino directo sin cambio.
- **Lo interesante**: un LLM de 2048 tokens puede cubrir una hora de reunión si lo usas como "map" y como "reduce". Límite conocido documentado: ~12 tramos (≈1 h de habla) caben en la fusión; más allá haría falta compresión jerárquica (mejora futura anotada).

### 5. Ask AI con RAG híbrido y citas al minuto
- **Qué hace**: preguntas al chat sobre la reunión y responde citando el momento del audio: "El presupuesto se aprobó [~40]" — con datos del minuto 40 aunque el transcript sea larguísimo y el contexto del modelo minúsculo.
- **Cómo**: índice BM25 en Dart puro (`transcript_index.dart`: chunks de ~50 palabras, cada uno sabe su minuto proporcional contra la duración real del audio) + capa semántica opcional con EmbeddingGemma 2 (~157 MB, instalación aditiva, no swap) fusionadas por reciprocal rank fusion.
- **Lo interesante**: BM25 solo es cero-descargas y ya resuelve; el embedder solo añade lo que el léxico no puede —paráfrasis, preguntas en otro idioma—. El test destapó un fix de diseño clave: la capa semántica debe correr AUNQUE el ranking léxico dé 0 resultados, exactamente porque son los casos que solo ella resuelve.

### 6. Waveform real + notas en vivo durante la grabación
- **Qué hace**: mientras grabas, las barras muestran el sonido REAL que se oye (no un jitter decorativo) y puedes anotar notas que llegan como tarjeta "Notes" al resumen final.
- **Cómo**: `onAmplitudeChanged` de `record` (dBFS) → normalización adaptativa: amplitud dividida por un pico reciente con decaimiento (semivida ~11 s) y suelo de ruido de sala. Las notas van sin timestamps (decisión de diseño) en `MeetingSession.notes`.
- **Lo interesante**: el mapeo fijo [-45, 0] dBFS no servía —el micrófono con habla normal nunca llega ahí—; la ganancia adaptativa da buen contraste a CUALQUIER nivel de entrada. Y el primer hotfix fue puro Flutter: pintar una lista mutada in-place nunca re-renderiza (los valores jamás se veían) — la pantalla envía una lista nueva por rebuild.

### 7. Historial persistente a prueba de crashes
- **Qué hace**: cada reunión es un JSON independiente en `Documents/meetings/<id>.json`; borrar una no toca a las demás; un crash a mitad de escritura jamás corrompe un archivo bueno.
- **Cómo**: escritura atómica (`<id>.json.tmp` + rename sobre el destino); migración one-time del histórico legacy (con `.bak` como red de seguridad); orden más-nueva-primero por construcción; `shared_preferences` queda solo para preferencias.
- **Lo interesante**: el aislamiento por reunión es deliberado — un archivo corrupto cuesta UNA reunión, no el historial completo.

### 8. Gestor de modelos: swap en caliente y modelos custom de HuggingFace
- **Qué hace**: desde la pantalla Models cambias Whisper tiny↔base, instalas otro LLM desde una URL pública de HuggingFace, o añades el embedder — sin reinstalar la app.
- **Cómo**: descargar (HttpClient propio, con salud) → activar el nuevo → solo entonces desinstalar el viejo → borrar su archivo. Selección persistida (`model_preferences`) y restaurada en el arranque con self-heal. Los formularios custom llegan prellenados con validación inline (https, huggingface.co, resolve/main, extensión correcta).
- **Lo interesante**: tres guerras reales documentadas: (1) `background_downloader` dejaba tareas "enqueued" para siempre en iOS nuevos (#529) → downloader propio con Range-resume (.part) y redirects MANUALES, porque el SDK de Dart pierde Accept-Encoding/Range en los saltos de redirect; (2) HF comprime a gzip los archivos pequeños aunque pidas identity — con health-checks (gzip/tflite/litertlm) y re-descarga in place; (3) el swap convivencial: ambos modelos coexisten en disco y memoria hasta que el nuevo se activa, y una descarga interrumpida se recupera sin re-descargar.

### 9. Reset total honesto
- **Qué hace**: "Delete all content" en Settings borra TODO — reuniones, notas, audios, modelos descargados y preferencias — y la app vuelve al onboarding igual que una instalación nueva. Popup que detalla el alcance completo y avisa de que no hay deshacer.
- **Cómo**: `AppReset.wipeAll()` con orden de operaciones cuidadoso: cerrar handles vivos del LLM → desinstalar registros (LLM por nombre, incluido custom activo; STT el activo) → resetear estado en memoria de los servicios → borrar directorios (`models`, `audio`, `meetings`) y el legacy → `prefs.clear()`. El redirect del router re-encamina al flujo de recién instalada.
- **Lo interesante**: el orden importa (handles vivos antes de desinstalar; estado vacío antes de navegar — el hotfix del crash post-wipe fue un `late final` re-asignado al re-ejecutar el provider).

### 10. La privacidad como estética
- **Qué hace**: desde el badge "100% Offline & Private" del onboarding hasta los indicadores del shell, la privacidad es la identidad del producto, no un ajuste escondido.
- **Cómo**: el pipeline entero es on-device; la única red es la descarga one-time de modelos. El diseño "Private Ambient Intelligence" usa el verde de privacidad y el lila de "Intelligence" como lenguaje visual.
- **Lo interesante**: prometer offline-real («torre sin red») obliga a que TODO esté en local — de ahí el resto del proyecto: modelos en el dispositivo, índice BM25 sin servidor, un solo JSON por reunión en Documents.

## Material de publicación (esqueleto sugerido)

- **Hook**: "Mi app transcribe y resume reuniones sin internet — y sobrevivió a un gzip fantasma, un bug del SDK de Dart y una ventana de 2.048 tokens."
- **Cuerpo**:
  1. La promesa local-first (qué audios/llms corren en el teléfono y por qué).
  2. El pipeline de punta a punta (grabación → chunking → Whisper → acta → chat).
  3. Las 3 guerras técnicas más jugosas: el stall de `background_downloader` (#529) y el downloader propio con redirects manuales; el gzip fantasma de HuggingFace que corrompía el tokenizer; presupuestar cada prompt en 2.048 tokens compartidos (clamp + salvage parser + freshChat).
  4. Lo que hace escala: map-reduce para actas de reuniones largas; RAG híbrido con citas al minuto.
  5. Qué haría distinto / qué falta (background + notificación, export transcript estándar, colores de speakers).
- **CTA**: repo + stack (Flutter · LiteRT · Whisper · Gemma · Dart puro).

## Paquete por feature (pubspec.yaml real)
- Estado: flutter_riverpod + hooks_riverpod ^3.4.3 (riverpod_annotation/generator disponibles, uso manual)
- Navegación: go_router ^18.1.1 (StatefulShellRoute, shell 4 tabs: Record/Home/Models/Settings)
- Grabación: record ^7.1.2 (WAV 16kHz mono 16-bit; onAmplitudeChanged → waveform)
- Pantalla activa / 2º plano: wakelock_plus ^1.8.2; flutter_foreground_task ^11.0.3 DECLARADO pero sin uso real aún (ver Pending)
- Permisos: permission_handler ^13.0.2
- STT: flutter_edge_ai_speech ^0.5.13 (Whisper LiteRT; tokenizer multilingüe de whisper-tiny compartido)
- LLM: flutter_edge_ai ^2.5.5 + flutter_edge_ai_litertlm ^1.19.1 (Gemma E2B .litertlm)
- Embeddings: runtime de flutter_edge_ai (embed()/fromFile, taskType retrieval*)
- Storage: path_provider ^2.1.6 (Documents/{models,audio,meetings}) + shared_preferences ^2.5.6 (solo prefs)
- Descargas: dart:io HttpClient PROPIO (core/downloads/http_model_downloader.dart) — background_downloader ELIMINADO (bug iOS #529, stall "enqueued" eterno); redirects MANUALES (Dart SDK pierde Accept-Encoding/Range en 3xx), Range-resume (.part), Accept-Encoding: identity, health-checks (gzip/tflite/litertlm), self-heal in place, stall_guard
- UI/exports: flutter_markdown_plus, share_plus, url_launcher, intl
- Branding (dev): flutter_launcher_icons + flutter_native_splash

## Modelos locales (litert-community @ HuggingFace, públicos)
- Whisper base f32 30s .tflite — 290 MB (default desde Fase 2; tiny 151 MB sigue descargable/swap)
- Gemma E2B .litertlm — ~2.6 GB (contexto 2048 tokens COMPARTIDOS → todos los prompts están presupuestados)
- EmbeddingGemma 2 text-270m .litertlm — ~157 MB (opcional, sección SEARCH)

## Arquitectura (lib/src/)
- core/ai: ai_manager, stt_service, llm_service, retrieval_service,
  transcript_index (BM25), transcript_cleaner (anti-alucinaciones Whisper:
  tags, loops de duplicados, tail colgante), embedder_service
- core/model: model_service, whisper_model_config, model_preferences, whisper_languages
- core/downloads: http_model_downloader + stall_guard
- core/storage: meeting_storage (JSON/reunión), app_reset, chat/onboarding storage
- core/audio: audio_recorder, chunk_processor (30s/5s overlap), wav_utils
- core/router + app_shell; features/{onboarding,meeting,shell}
- ui/{theme,components}: tokens del diseño + componentes reutilizables
- Regla de trabajo: revisar mockup en docs/design/old/<screen>/code.html antes
  de TODO cambio visual; iconos Material estándar sin variantes FILL; sin live
  transcript preview (decisión permanente)

## Flujo actual del pipeline
run() en processing_provider → STT chunked (+ limpieza) → análisis directo si
≤4000 chars, si no MAP (bullets por tramo, freshChat por llamada) + REDUCE
(prompt de análisis con guard "cubre el inicio, medio y final") → JSON
tolerante (salvage parser) → guarda reunión. Q&A: freshChat por turno +
contexto compuesto (summary/keyPoints/actionItems + top-5 chunks RAG con
[~minuto]) + clamp. Cada request = sesión nueva (el chat longevo reventaba
la ventana de 2048).

## Dónde buscar más (mapa de docs)
- docs/planning/action-plan.md — fases, decisiones del usuario, hotfixes con root cause
- docs/agents.md — bitácora técnica por fecha (la fuente más densa)
- docs/planning/todo.md — checklist
- docs/architecture.md — spec original (versiones de paquetes DESACTUALIZADAS: mira pubspec.yaml)
- docs/design/old/** — mockups canónicos archivados

## Deuda / pendientes de verificación
- Fases 8, 9 e icono/splash: sin prueba del usuario aún
- Tilde duplicada (´ó): DeadKeySanitizingFormatter aplicado; pendiente confirmar
- Reportar upstream: bug de background_downloader #529 y el bug del SDK de Dart (headers no reenviados en redirects)
- Research: whisper base int8 (~74 MB), más LLMs; compresión jerárquica del map-reduce (reuniones >1h)

# Pending task

Ya he hecho el mismo speach de unos 7 minutos de audio. Habría que revisar el run in background y ver en que sistemas operativos funciona y como funciona así como mandar una notificación en local indicando que ya está terminado en caso de que se pueda poner en segundo plano la app. Habria que crear una nueva fase con todo eso para hacerlo. Porque ahora entre el cambio de whisper y que los meeting pueden ser más largo a lo mejor dura el procesamiento minutos u horas. Con lo que es interesante que se quede en segundo plano trabajando mientras puedes por ejemplo mirar el correo o enviar mensajes. 

tambien estaría bien tener el tiempo que tardó en procesarse todo y que se ponga la parte de summary. 

Revisando la parte de summary me he dado cuenta de que el speaker 1 tiene un color azul y el resto tienen otro pero el mismo para todos, deberían a lo mejor autogenerarse los colores. Se puede crear una regla que vaya cambiando parametros de los colores prohibiendo el blanco y el negro.

Habría que tener un export transcript para poder descargar el transcript completo, y que se pueda compartir. Debería ser en un formato standar para cualquier llm lo pueda leer. 
