// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'form_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The view model of one form (`authFormProvider(form)`): controllers and
/// focus for text fields, values for the others, and when to show which
/// error.
///
/// Errors show once a field has lost focus (or after a submit), then update
/// as the user types. Errors from the last submit (including the server's)
/// stay until their field is edited.
///
/// Kept alive as long as its `AuthScope`, so going back from the code step
/// finds the sign-up form as the user left it.

@ProviderFor(AuthFormNotifier)
final authFormProvider = AuthFormNotifierFamily._();

/// The view model of one form (`authFormProvider(form)`): controllers and
/// focus for text fields, values for the others, and when to show which
/// error.
///
/// Errors show once a field has lost focus (or after a submit), then update
/// as the user types. Errors from the last submit (including the server's)
/// stay until their field is edited.
///
/// Kept alive as long as its `AuthScope`, so going back from the code step
/// finds the sign-up form as the user left it.
final class AuthFormNotifierProvider
    extends $NotifierProvider<AuthFormNotifier, AuthFormState> {
  /// The view model of one form (`authFormProvider(form)`): controllers and
  /// focus for text fields, values for the others, and when to show which
  /// error.
  ///
  /// Errors show once a field has lost focus (or after a submit), then update
  /// as the user types. Errors from the last submit (including the server's)
  /// stay until their field is edited.
  ///
  /// Kept alive as long as its `AuthScope`, so going back from the code step
  /// finds the sign-up form as the user left it.
  AuthFormNotifierProvider._({
    required AuthFormNotifierFamily super.from,
    required AuthFormId super.argument,
  }) : super(
         retry: null,
         name: r'authFormProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  static final $allTransitiveDependencies0 = authEnvironmentProvider;
  static final $allTransitiveDependencies1 = fieldRulesProvider;
  static final $allTransitiveDependencies2 = authStateProvider;
  static final $allTransitiveDependencies3 =
      AuthStateNotifierProvider.$allTransitiveDependencies0;

  @override
  String debugGetCreateSourceHash() => _$authFormNotifierHash();

  @override
  String toString() {
    return r'authFormProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AuthFormNotifier create() => AuthFormNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthFormState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthFormState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AuthFormNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$authFormNotifierHash() => r'fee55767acfc751fbd5e3699cd67d820cb9e2840';

/// The view model of one form (`authFormProvider(form)`): controllers and
/// focus for text fields, values for the others, and when to show which
/// error.
///
/// Errors show once a field has lost focus (or after a submit), then update
/// as the user types. Errors from the last submit (including the server's)
/// stay until their field is edited.
///
/// Kept alive as long as its `AuthScope`, so going back from the code step
/// finds the sign-up form as the user left it.

final class AuthFormNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          AuthFormNotifier,
          AuthFormState,
          AuthFormState,
          AuthFormState,
          AuthFormId
        > {
  AuthFormNotifierFamily._()
    : super(
        retry: null,
        name: r'authFormProvider',
        dependencies: <ProviderOrFamily>[
          authEnvironmentProvider,
          fieldRulesProvider,
          authStateProvider,
        ],
        $allTransitiveDependencies: <ProviderOrFamily>{
          AuthFormNotifierProvider.$allTransitiveDependencies0,
          AuthFormNotifierProvider.$allTransitiveDependencies1,
          AuthFormNotifierProvider.$allTransitiveDependencies2,
          AuthFormNotifierProvider.$allTransitiveDependencies3,
        },
        isAutoDispose: false,
      );

  /// The view model of one form (`authFormProvider(form)`): controllers and
  /// focus for text fields, values for the others, and when to show which
  /// error.
  ///
  /// Errors show once a field has lost focus (or after a submit), then update
  /// as the user types. Errors from the last submit (including the server's)
  /// stay until their field is edited.
  ///
  /// Kept alive as long as its `AuthScope`, so going back from the code step
  /// finds the sign-up form as the user left it.

  AuthFormNotifierProvider call(AuthFormId form) =>
      AuthFormNotifierProvider._(argument: form, from: this);

  @override
  String toString() => r'authFormProvider';
}

/// The view model of one form (`authFormProvider(form)`): controllers and
/// focus for text fields, values for the others, and when to show which
/// error.
///
/// Errors show once a field has lost focus (or after a submit), then update
/// as the user types. Errors from the last submit (including the server's)
/// stay until their field is edited.
///
/// Kept alive as long as its `AuthScope`, so going back from the code step
/// finds the sign-up form as the user left it.

abstract class _$AuthFormNotifier extends $Notifier<AuthFormState> {
  late final _$args = ref.$arg as AuthFormId;
  AuthFormId get form => _$args;

  AuthFormState build(AuthFormId form);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AuthFormState, AuthFormState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AuthFormState, AuthFormState>,
              AuthFormState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
