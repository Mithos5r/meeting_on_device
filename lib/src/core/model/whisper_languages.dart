/// Selectable Whisper output languages for the recording screen.
///
/// 'auto' is NOT detection: Whisper's default transcribes into English, so
/// the pill and picker label it honestly. Manual codes are bare lowercase
/// Whisper codes.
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

const kWhisperLanguages = [
  WhisperLanguage(
    code: 'auto',
    label: 'Auto — English output (Whisper default)',
    shortLabel: 'EN (Whisper Auto)',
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
