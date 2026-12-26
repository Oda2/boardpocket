import 'package:shared_preferences/shared_preferences.dart';

import '../catalog/catalog_snapshot.dart';

/// First-open experience: a short tutorial + the optional full-base
/// download card, shown once. People updating from a version that
/// bundled the base get a single notice instead of the tutorial.
/// Nothing here downloads anything; the download itself only starts
/// from the explicit tap on its card (see CatalogBaseDownloadService).
enum OnboardingDecision {
  /// Nothing to show (already seen, or base already downloaded).
  none,

  /// Fresh install: tutorial cards + download card.
  tutorial,

  /// Existing user without the downloaded base: one-time notice.
  upgradeNotice,
}

const onboardingDoneKey = 'onboarding_done_v1';
const catalogNoticeDoneKey = 'catalog_base_notice_done_v1';

/// Keys an existing install would already have written. Their
/// presence (or a non-empty collection / applied catalog overlay)
/// means "updating user", not "fresh install".
const _existingInstallKeys = [
  'user_name',
  'theme_mode',
  'dark_mode',
  'language',
  'catalog_overlay_v1',
];

class OnboardingService {
  OnboardingService({CatalogSnapshotStore? snapshotStore})
    : _snapshotStore = snapshotStore ?? FileCatalogSnapshotStore();

  final CatalogSnapshotStore _snapshotStore;

  /// Pure decision, separated for tests.
  static OnboardingDecision decide({
    required bool onboardingDone,
    required bool noticeDone,
    required bool hasExistingData,
    required bool hasFullBase,
  }) {
    if (onboardingDone) {
      // Tutorial seen; the upgrade notice is only for people who
      // never saw onboarding because they predate it.
      return OnboardingDecision.none;
    }
    if (!hasExistingData) return OnboardingDecision.tutorial;
    if (noticeDone || hasFullBase) return OnboardingDecision.none;
    return OnboardingDecision.upgradeNotice;
  }

  Future<OnboardingDecision> check({required bool hasCollection}) async {
    final prefs = await SharedPreferences.getInstance();
    final hasExistingData =
        hasCollection ||
        _existingInstallKeys.any((key) => prefs.containsKey(key));
    return decide(
      onboardingDone: prefs.getBool(onboardingDoneKey) ?? false,
      noticeDone: prefs.getBool(catalogNoticeDoneKey) ?? false,
      hasExistingData: hasExistingData,
      hasFullBase: await _snapshotStore.meta() != null,
    );
  }

  /// Marks the tutorial as seen (finished or skipped — never nag).
  Future<void> markOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onboardingDoneKey, true);
    await prefs.setBool(catalogNoticeDoneKey, true);
  }

  /// Marks the one-time upgrade notice as seen.
  Future<void> markNoticeDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(catalogNoticeDoneKey, true);
    // They are an existing user: never show the tutorial later.
    await prefs.setBool(onboardingDoneKey, true);
  }
}
