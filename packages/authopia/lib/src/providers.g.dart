// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The [AuthEnvironment] of the nearest `AuthScope` (or `AuthFlow`).
///
/// Overridden by `AuthScope`; reading it outside one is an error.

@ProviderFor(authEnvironment)
final authEnvironmentProvider = AuthEnvironmentProvider._();

/// The [AuthEnvironment] of the nearest `AuthScope` (or `AuthFlow`).
///
/// Overridden by `AuthScope`; reading it outside one is an error.

final class AuthEnvironmentProvider
    extends
        $FunctionalProvider<AuthEnvironment, AuthEnvironment, AuthEnvironment>
    with $Provider<AuthEnvironment> {
  /// The [AuthEnvironment] of the nearest `AuthScope` (or `AuthFlow`).
  ///
  /// Overridden by `AuthScope`; reading it outside one is an error.
  AuthEnvironmentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authEnvironmentProvider',
        isAutoDispose: false,
        dependencies: <ProviderOrFamily>[],
        $allTransitiveDependencies: <ProviderOrFamily>[],
      );

  @override
  String debugGetCreateSourceHash() => _$authEnvironmentHash();

  @$internal
  @override
  $ProviderElement<AuthEnvironment> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AuthEnvironment create(Ref ref) {
    return authEnvironment(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthEnvironment value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthEnvironment>(value),
    );
  }
}

String _$authEnvironmentHash() => r'14732f69e1adfec0b2fc95fde64cf4bc071b006a';

/// Replaces the app rules of one field of one form.
///
/// `null` (the default) keeps the rules from the config. Override it in a
/// `ProviderScope`, at the root or around part of the app:
///
/// ```dart
/// ProviderScope(
///   overrides: [
///     fieldRulesProvider((form: .signUp, field: 'password'))
///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
///   ],
///   child: AuthFlow(config: config, skin: skin),
/// )
/// ```
///
/// Built-in rules (the field kind's type checks) always stay.

@ProviderFor(fieldRules)
final fieldRulesProvider = FieldRulesFamily._();

/// Replaces the app rules of one field of one form.
///
/// `null` (the default) keeps the rules from the config. Override it in a
/// `ProviderScope`, at the root or around part of the app:
///
/// ```dart
/// ProviderScope(
///   overrides: [
///     fieldRulesProvider((form: .signUp, field: 'password'))
///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
///   ],
///   child: AuthFlow(config: config, skin: skin),
/// )
/// ```
///
/// Built-in rules (the field kind's type checks) always stay.

final class FieldRulesProvider
    extends $FunctionalProvider<List<Rule>?, List<Rule>?, List<Rule>?>
    with $Provider<List<Rule>?> {
  /// Replaces the app rules of one field of one form.
  ///
  /// `null` (the default) keeps the rules from the config. Override it in a
  /// `ProviderScope`, at the root or around part of the app:
  ///
  /// ```dart
  /// ProviderScope(
  ///   overrides: [
  ///     fieldRulesProvider((form: .signUp, field: 'password'))
  ///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
  ///   ],
  ///   child: AuthFlow(config: config, skin: skin),
  /// )
  /// ```
  ///
  /// Built-in rules (the field kind's type checks) always stay.
  FieldRulesProvider._({
    required FieldRulesFamily super.from,
    required FieldKey super.argument,
  }) : super(
         retry: null,
         name: r'fieldRulesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$fieldRulesHash();

  @override
  String toString() {
    return r'fieldRulesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<Rule>?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<Rule>? create(Ref ref) {
    final argument = this.argument as FieldKey;
    return fieldRules(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Rule>? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Rule>?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FieldRulesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$fieldRulesHash() => r'e582508a361514b0f11675c27a6a7dd4b07ce42c';

/// Replaces the app rules of one field of one form.
///
/// `null` (the default) keeps the rules from the config. Override it in a
/// `ProviderScope`, at the root or around part of the app:
///
/// ```dart
/// ProviderScope(
///   overrides: [
///     fieldRulesProvider((form: .signUp, field: 'password'))
///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
///   ],
///   child: AuthFlow(config: config, skin: skin),
/// )
/// ```
///
/// Built-in rules (the field kind's type checks) always stay.

final class FieldRulesFamily extends $Family
    with $FunctionalFamilyOverride<List<Rule>?, FieldKey> {
  FieldRulesFamily._()
    : super(
        retry: null,
        name: r'fieldRulesProvider',
        dependencies: <ProviderOrFamily>[],
        $allTransitiveDependencies: <ProviderOrFamily>[],
        isAutoDispose: true,
      );

  /// Replaces the app rules of one field of one form.
  ///
  /// `null` (the default) keeps the rules from the config. Override it in a
  /// `ProviderScope`, at the root or around part of the app:
  ///
  /// ```dart
  /// ProviderScope(
  ///   overrides: [
  ///     fieldRulesProvider((form: .signUp, field: 'password'))
  ///         .overrideWithValue([.minLength(12), .hasDigit(), .hasSymbol()]),
  ///   ],
  ///   child: AuthFlow(config: config, skin: skin),
  /// )
  /// ```
  ///
  /// Built-in rules (the field kind's type checks) always stay.

  FieldRulesProvider call(FieldKey key) =>
      FieldRulesProvider._(argument: key, from: this);

  @override
  String toString() => r'fieldRulesProvider';
}

/// The flow machine of the nearest `AuthScope`.

@ProviderFor(authMachine)
final authMachineProvider = AuthMachineProvider._();

/// The flow machine of the nearest `AuthScope`.

final class AuthMachineProvider
    extends
        $FunctionalProvider<
          AuthMachine<Object?>,
          AuthMachine<Object?>,
          AuthMachine<Object?>
        >
    with $Provider<AuthMachine<Object?>> {
  /// The flow machine of the nearest `AuthScope`.
  AuthMachineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authMachineProvider',
        isAutoDispose: false,
        dependencies: <ProviderOrFamily>[
          authEnvironmentProvider,
          fieldRulesProvider,
        ],
        $allTransitiveDependencies: <ProviderOrFamily>[
          AuthMachineProvider.$allTransitiveDependencies0,
          AuthMachineProvider.$allTransitiveDependencies1,
        ],
      );

  static final $allTransitiveDependencies0 = authEnvironmentProvider;
  static final $allTransitiveDependencies1 = fieldRulesProvider;

  @override
  String debugGetCreateSourceHash() => _$authMachineHash();

  @$internal
  @override
  $ProviderElement<AuthMachine<Object?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AuthMachine<Object?> create(Ref ref) {
    return authMachine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthMachine<Object?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthMachine<Object?>>(value),
    );
  }
}

String _$authMachineHash() => r'cb750f346b8f5587633fc44fdaf7a2ad85a6562a';

/// The current [AuthState] of the nearest `AuthScope`, as
/// `authStateProvider`.
///
/// Watch it to react to the flow, for example to redirect with go_router;
/// send events with `ref.read(authStateProvider.notifier).dispatch(...)`.

@ProviderFor(AuthStateNotifier)
final authStateProvider = AuthStateNotifierProvider._();

/// The current [AuthState] of the nearest `AuthScope`, as
/// `authStateProvider`.
///
/// Watch it to react to the flow, for example to redirect with go_router;
/// send events with `ref.read(authStateProvider.notifier).dispatch(...)`.
final class AuthStateNotifierProvider
    extends $NotifierProvider<AuthStateNotifier, AuthState<Object?>> {
  /// The current [AuthState] of the nearest `AuthScope`, as
  /// `authStateProvider`.
  ///
  /// Watch it to react to the flow, for example to redirect with go_router;
  /// send events with `ref.read(authStateProvider.notifier).dispatch(...)`.
  AuthStateNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'authStateProvider',
        isAutoDispose: false,
        dependencies: <ProviderOrFamily>[authMachineProvider],
        $allTransitiveDependencies: <ProviderOrFamily>[
          AuthStateNotifierProvider.$allTransitiveDependencies0,
          AuthStateNotifierProvider.$allTransitiveDependencies1,
          AuthStateNotifierProvider.$allTransitiveDependencies2,
        ],
      );

  static final $allTransitiveDependencies0 = authMachineProvider;
  static final $allTransitiveDependencies1 =
      AuthMachineProvider.$allTransitiveDependencies0;
  static final $allTransitiveDependencies2 =
      AuthMachineProvider.$allTransitiveDependencies1;

  @override
  String debugGetCreateSourceHash() => _$authStateNotifierHash();

  @$internal
  @override
  AuthStateNotifier create() => AuthStateNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AuthState<Object?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AuthState<Object?>>(value),
    );
  }
}

String _$authStateNotifierHash() => r'58b62d393af595a9254ead75dd276c76ec268c2e';

/// The current [AuthState] of the nearest `AuthScope`, as
/// `authStateProvider`.
///
/// Watch it to react to the flow, for example to redirect with go_router;
/// send events with `ref.read(authStateProvider.notifier).dispatch(...)`.

abstract class _$AuthStateNotifier extends $Notifier<AuthState<Object?>> {
  AuthState<Object?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AuthState<Object?>, AuthState<Object?>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AuthState<Object?>, AuthState<Object?>>,
              AuthState<Object?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
