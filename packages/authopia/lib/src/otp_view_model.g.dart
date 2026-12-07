// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'otp_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The view model of the code step (`otpProvider`): its controller and
/// focus, auto-submit when the code is complete, and the resend countdown.
///
/// Disposed when the code step is no longer shown, which also stops the
/// countdown timer; a later code step starts with an empty input.

@ProviderFor(OtpNotifier)
final otpProvider = OtpNotifierProvider._();

/// The view model of the code step (`otpProvider`): its controller and
/// focus, auto-submit when the code is complete, and the resend countdown.
///
/// Disposed when the code step is no longer shown, which also stops the
/// countdown timer; a later code step starts with an empty input.
final class OtpNotifierProvider
    extends $NotifierProvider<OtpNotifier, OtpInputState> {
  /// The view model of the code step (`otpProvider`): its controller and
  /// focus, auto-submit when the code is complete, and the resend countdown.
  ///
  /// Disposed when the code step is no longer shown, which also stops the
  /// countdown timer; a later code step starts with an empty input.
  OtpNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'otpProvider',
        isAutoDispose: true,
        dependencies: <ProviderOrFamily>[
          authEnvironmentProvider,
          authStateProvider,
        ],
        $allTransitiveDependencies: <ProviderOrFamily>{
          OtpNotifierProvider.$allTransitiveDependencies0,
          OtpNotifierProvider.$allTransitiveDependencies1,
          OtpNotifierProvider.$allTransitiveDependencies2,
          OtpNotifierProvider.$allTransitiveDependencies3,
        },
      );

  static final $allTransitiveDependencies0 = authEnvironmentProvider;
  static final $allTransitiveDependencies1 = authStateProvider;
  static final $allTransitiveDependencies2 =
      AuthStateNotifierProvider.$allTransitiveDependencies0;
  static final $allTransitiveDependencies3 =
      AuthStateNotifierProvider.$allTransitiveDependencies2;

  @override
  String debugGetCreateSourceHash() => _$otpNotifierHash();

  @$internal
  @override
  OtpNotifier create() => OtpNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OtpInputState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OtpInputState>(value),
    );
  }
}

String _$otpNotifierHash() => r'4fc8c89863e0512860511a603b533e956be127e7';

/// The view model of the code step (`otpProvider`): its controller and
/// focus, auto-submit when the code is complete, and the resend countdown.
///
/// Disposed when the code step is no longer shown, which also stops the
/// countdown timer; a later code step starts with an empty input.

abstract class _$OtpNotifier extends $Notifier<OtpInputState> {
  OtpInputState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OtpInputState, OtpInputState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OtpInputState, OtpInputState>,
              OtpInputState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
