import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/onboarding_storage.dart';

final onboardingStorageProvider = Provider<OnboardingStorage>((ref) {
  return OnboardingStorage();
});

class OnboardingNotifier extends Notifier<bool> {
  // NOT `late final` — same re-build safety as MeetingNotifier (Riverpod
  // re-runs build() on the same instance when invalidated).
  late OnboardingStorage _storage;

  @override
  bool build() {
    _storage = ref.watch(onboardingStorageProvider);
    _init();
    return false;
  }

  Future<void> _init() async {
    state = await _storage.isOnboardingCompleted();
  }

  Future<void> completeOnboarding() async {
    await _storage.setOnboardingCompleted(true);
    state = true;
  }

  Future<void> resetOnboarding() async {
    await _storage.setOnboardingCompleted(false);
    state = false;
  }
}

final onboardingProvider = NotifierProvider<OnboardingNotifier, bool>(
  OnboardingNotifier.new,
);
