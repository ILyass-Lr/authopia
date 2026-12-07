import 'package:collection/collection.dart';

import '../validation/field_error.dart';

/// Why an auth call failed, as a code the app maps to localized text.
///
/// Comes from the app's `FailureMapper` or, failing that,
/// `defaultFailure`. There is deliberately no "account not found": backends
/// should not reveal which accounts exist.
sealed class AuthFailure {
  const AuthFailure();

  List<Object?> get _props => switch (this) {
    InvalidCredentials() ||
    AccountExists() ||
    AccountNotVerified() ||
    WrongCode() ||
    CodeExpired() ||
    NetworkFailure() ||
    UnexpectedResponse() => const [],
    TooManyAttempts(:final retryAfter) => [retryAfter],
    ServerFieldErrors(:final errors) => [errors],
    ServerFailure(:final statusCode) => [statusCode],
    AppFailure(:final code, :final params) => [code, params],
  };

  @override
  bool operator ==(Object other) =>
      other is AuthFailure &&
      other.runtimeType == runtimeType &&
      const DeepCollectionEquality().equals(_props, other._props);

  @override
  int get hashCode =>
      Object.hash(runtimeType, const DeepCollectionEquality().hash(_props));

  @override
  String toString() => '$runtimeType(${_props.join(', ')})';
}

/// The identifier or password is wrong.
final class const InvalidCredentials() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// Sign-up: an account with this identifier already exists.
final class const AccountExists() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// Sign-in: the account exists but its sign-up code was never entered.
///
/// With OTP sign-up verification, the flow does not show this: it sends a
/// new code and moves to the code step.
final class const AccountNotVerified() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// The code is wrong.
final class const WrongCode() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// The code has expired; the user should ask for a new one.
final class const CodeExpired() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// Rate limited.
final class const TooManyAttempts({
  /// How long to wait, when the server says.
  final Duration? retryAfter,
}) extends AuthFailure {
  /// Creates the failure.
  this;
}

/// The server rejected some fields. The flow shows these under the fields
/// (in `AuthState.fieldErrors`), not as a failure.
final class const ServerFieldErrors(
  /// The error of each rejected field, by field name. Use `ServerMessage`
  /// for errors the server describes in words.
  final Map<String, FieldError> errors,
) extends AuthFailure {
  /// Creates the failure.
  this;
}

/// No response: no connection, or a timeout.
final class const NetworkFailure() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// An error status nothing more specific was found for.
final class const ServerFailure(
  /// The HTTP status code.
  final int statusCode,
) extends AuthFailure {
  /// Creates the failure.
  this;
}

/// A success response the app's `parse` could not read (or no JSON object
/// at all).
final class const UnexpectedResponse() extends AuthFailure {
  /// Creates the failure.
  this;
}

/// An app-specific failure, such as a suspended account.
final class const AppFailure(
  /// A namespaced code, such as `app:accountSuspended`.
  final String code, [

  /// Values for the localized message.
  final Map<String, Object?> params = const {},
]) extends AuthFailure {
  /// Creates the failure.
  this;
}

/// A one-off message for the user after a transition, as a code.
enum AuthNotice {
  /// Sign-up worked; the user now signs in.
  accountCreated,

  /// The sign-up code was accepted; the user now signs in.
  accountVerified,

  /// The password was reset; the user now signs in.
  passwordChanged,

  /// A new code was sent.
  codeSent,
}
