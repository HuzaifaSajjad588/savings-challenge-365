import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'challenge_provider.dart';

class OnboardingNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.read(challengeRepositoryProvider).isOnboardingCompleted();
  }

  Future<void> completeOnboarding() async {
    await ref.read(challengeRepositoryProvider).markOnboardingCompleted();
    state = true;
  }

  Future<void> resetOnboarding() async {
    await ref.read(challengeRepositoryProvider).clearOnboardingCompleted();
    state = false;
  }
}

final onboardingCompletedProvider =
    NotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);
