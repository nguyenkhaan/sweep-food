// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'onboarding_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether this account has finished (or skipped) onboarding. A device-wide
/// legacy flag must never suppress setup for another account on the same phone.

@ProviderFor(OnboardingController)
final onboardingControllerProvider = OnboardingControllerProvider._();

/// Whether this account has finished (or skipped) onboarding. A device-wide
/// legacy flag must never suppress setup for another account on the same phone.
final class OnboardingControllerProvider
    extends $NotifierProvider<OnboardingController, bool> {
  /// Whether this account has finished (or skipped) onboarding. A device-wide
  /// legacy flag must never suppress setup for another account on the same phone.
  OnboardingControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onboardingControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onboardingControllerHash();

  @$internal
  @override
  OnboardingController create() => OnboardingController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$onboardingControllerHash() =>
    r'f15efb602cbc4dbe031a84a6c87898a3bd2cecb2';

/// Whether this account has finished (or skipped) onboarding. A device-wide
/// legacy flag must never suppress setup for another account on the same phone.

abstract class _$OnboardingController extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// The persisted diet mode chosen at onboarding (A-05) and synced with
/// `users.preferences.diet` via `PATCH /users/profile`.

@ProviderFor(DietaryPreferenceController)
final dietaryPreferenceControllerProvider =
    DietaryPreferenceControllerProvider._();

/// The persisted diet mode chosen at onboarding (A-05) and synced with
/// `users.preferences.diet` via `PATCH /users/profile`.
final class DietaryPreferenceControllerProvider
    extends $NotifierProvider<DietaryPreferenceController, DietaryPreference?> {
  /// The persisted diet mode chosen at onboarding (A-05) and synced with
  /// `users.preferences.diet` via `PATCH /users/profile`.
  DietaryPreferenceControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dietaryPreferenceControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dietaryPreferenceControllerHash();

  @$internal
  @override
  DietaryPreferenceController create() => DietaryPreferenceController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DietaryPreference? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DietaryPreference?>(value),
    );
  }
}

String _$dietaryPreferenceControllerHash() =>
    r'b3e58e82f25a61bd511c3c69d7ec1277f8b600ef';

/// The persisted diet mode chosen at onboarding (A-05) and synced with
/// `users.preferences.diet` via `PATCH /users/profile`.

abstract class _$DietaryPreferenceController
    extends $Notifier<DietaryPreference?> {
  DietaryPreference? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<DietaryPreference?, DietaryPreference?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DietaryPreference?, DietaryPreference?>,
              DietaryPreference?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
