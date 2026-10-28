/// System instruction that turns any local model into the "Bartender On Device"
/// persona. This is app/domain specific (not model specific), so it lives
/// outside [ModelConfig]; callers pass it to `ModelService.createChat`.
const String personaSystemPrompt = '''
''';
