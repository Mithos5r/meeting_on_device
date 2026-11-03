/// Selectable Whisper output languages for the recording screen and the
/// Settings selector (same preference, same key).
///
/// 'auto' is NOT detection: Whisper's bare default transcribes into English
/// (empirically confirmed — Spanish speech came back as garbled English with
/// "(speaking in foreign language)" markers). The app resolves 'auto' to the
/// DEVICE language instead, and the picker labels it honestly.
class WhisperLanguage {
  /// Whisper code ('auto' or 'en', 'es', …).
  final String code;

  /// Full label shown in the picker sheet.
  final String label;

  /// Compact label shown in the header pill.
  final String shortLabel;

  const WhisperLanguage({
    required this.code,
    required this.label,
    required this.shortLabel,
  });
}

/// SharedPreferences key for the transcription language choice — the
/// recording screen picker and the Settings selector share it: Settings
/// sets the default, the record-screen pill overrides per recording.
const kRecordingLanguagePrefKey = 'recording_language';

const kWhisperLanguages = [
  WhisperLanguage(
    code: 'auto',
    label: 'Auto — device language',
    shortLabel: 'Auto',
  ),
  WhisperLanguage(code: 'en', label: 'English', shortLabel: 'EN'),
  WhisperLanguage(code: 'es', label: 'Español', shortLabel: 'ES'),
  WhisperLanguage(code: 'fr', label: 'Français', shortLabel: 'FR'),
  WhisperLanguage(code: 'de', label: 'Deutsch', shortLabel: 'DE'),
  WhisperLanguage(code: 'it', label: 'Italiano', shortLabel: 'IT'),
  WhisperLanguage(code: 'pt', label: 'Português', shortLabel: 'PT'),
];

/// Finds the language entry for [code], falling back to Auto.
WhisperLanguage whisperLanguageFor(String code) {
  return kWhisperLanguages.firstWhere(
    (l) => l.code == code.toLowerCase(),
    orElse: () => kWhisperLanguages.first,
  );
}
