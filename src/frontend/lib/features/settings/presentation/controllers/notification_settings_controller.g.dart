// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_settings_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// P-04 Cài đặt thông báo. Hydrates immediately from local SharedPreferences,
/// then syncs bidirectionally with `GET`/`PATCH /api/notifications/preferences`
/// and re-schedules local near-expiry reminders on every change.

@ProviderFor(NotificationSettingsController)
final notificationSettingsControllerProvider =
    NotificationSettingsControllerProvider._();

/// P-04 Cài đặt thông báo. Hydrates immediately from local SharedPreferences,
/// then syncs bidirectionally with `GET`/`PATCH /api/notifications/preferences`
/// and re-schedules local near-expiry reminders on every change.
final class NotificationSettingsControllerProvider
    extends
        $NotifierProvider<
          NotificationSettingsController,
          NotificationPreferences
        > {
  /// P-04 Cài đặt thông báo. Hydrates immediately from local SharedPreferences,
  /// then syncs bidirectionally with `GET`/`PATCH /api/notifications/preferences`
  /// and re-schedules local near-expiry reminders on every change.
  NotificationSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notificationSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notificationSettingsControllerHash();

  @$internal
  @override
  NotificationSettingsController create() => NotificationSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationPreferences value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationPreferences>(value),
    );
  }
}

String _$notificationSettingsControllerHash() =>
    r'4c55021e277a06df0dc79f981ed4c565c8529ae0';

/// P-04 Cài đặt thông báo. Hydrates immediately from local SharedPreferences,
/// then syncs bidirectionally with `GET`/`PATCH /api/notifications/preferences`
/// and re-schedules local near-expiry reminders on every change.

abstract class _$NotificationSettingsController
    extends $Notifier<NotificationPreferences> {
  NotificationPreferences build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<NotificationPreferences, NotificationPreferences>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<NotificationPreferences, NotificationPreferences>,
              NotificationPreferences,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
