import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What a skin needs to draw one field. Labels are the skin's: map [name]
/// (and the spec) to localized text, and [error] to a message.
sealed class FieldViewState {
  const FieldViewState();

  /// The field's name in the form.
  String get name;

  /// The field's configuration.
  FieldSpec get spec;

  /// The error to show, or `null`.
  FieldError? get error;

  /// Whether the user can edit it (not while a call is in flight).
  bool get enabled;
}

/// A text input: identifier, free text, password or its confirmation.
final class TextFieldViewState(
  @override final String name, {
  @override required final FieldSpec spec,

  /// The text. Owned by the form; do not dispose.
  required final TextEditingController controller,

  /// The focus. Owned by the form; do not dispose.
  required final FocusNode focusNode,

  /// The keyboard to show.
  required final TextInputType keyboardType,

  /// Autofill hints, from `AutofillHints`.
  required final List<String> autofillHints,

  /// Whether to hide the text (passwords).
  required final bool obscureText,

  /// How to capitalize (names).
  required final TextCapitalization textCapitalization,

  /// The keyboard action button: next field, or done.
  required final TextInputAction textInputAction,

  /// Formatters to apply.
  final List<TextInputFormatter> inputFormatters = const [],

  /// Call from the input's `onSubmitted`: moves to the next field or
  /// submits.
  required final VoidCallback onSubmitted,

  @override final FieldError? error,
  @override final bool enabled = true,
}) extends FieldViewState {
  /// Creates the view state.
  this;
}

/// A checkbox (such as accepting terms).
final class CheckboxViewState(
  @override final String name, {
  @override required final FieldSpec spec,

  /// Whether it is checked.
  required final bool value,

  /// Call when the user toggles it.
  required final ValueChanged<bool> onChanged,
  @override final FieldError? error,
  @override final bool enabled = true,
}) extends FieldViewState {
  /// Creates the view state.
  this;
}

/// A date, time or date-time. The skin shows a picker (or a typed input it
/// parses itself) and reports the value as ISO 8601.
final class DateFieldViewState(
  @override final String name, {
  @override required final FieldSpec spec,

  /// Which ISO shape the value has.
  required final DateFieldMode mode,

  /// The value as ISO 8601 (`YYYY-MM-DD`, `HH:MM` or `YYYY-MM-DDTHH:MM`),
  /// or empty.
  required final String value,

  /// Call with the new ISO value.
  required final ValueChanged<String> onChanged,
  @override final FieldError? error,
  @override final bool enabled = true,
}) extends FieldViewState {
  /// Creates the view state.
  this;
}

/// One value out of fixed options (a dropdown or radio group).
final class ChoiceFieldViewState(
  @override final String name, {
  @override required final FieldSpec spec,

  /// The option codes; their labels are the skin's.
  required final List<String> options,

  /// The chosen code, or empty.
  required final String value,

  /// Call with the chosen code.
  required final ValueChanged<String> onChanged,
  @override final FieldError? error,
  @override final bool enabled = true,
}) extends FieldViewState {
  /// Creates the view state.
  this;
}

/// The main button of a step.
enum AuthAction {
  /// Sign in.
  signIn,

  /// Create the account.
  signUp,

  /// Send the reset code.
  sendResetCode,

  /// Check the code.
  verifyCode,

  /// Save the new password.
  setNewPassword,
}

/// A secondary navigation of a step.
enum AuthLink {
  /// From sign-in to sign-up.
  createAccount,

  /// From sign-in to password reset.
  forgotPassword,

  /// Back to sign-in ("Already have an account?").
  signIn,

  /// One step back.
  back,
}

/// The main button.
final class ActionViewState(
  /// Which action it is, for its label.
  final AuthAction action, {

  /// Whether a call is in flight (show progress).
  final bool busy = false,

  /// Whether it can be pressed.
  final bool enabled = true,

  /// Call when pressed.
  required final VoidCallback onPressed,
}) {
  /// Creates the view state.
  this;
}

/// A secondary navigation.
final class LinkViewState(
  /// Which link it is, for its label.
  final AuthLink link, {

  /// Call when pressed.
  required final VoidCallback onPressed,

  /// Whether it can be pressed.
  final bool enabled = true,
}) {
  /// Creates the view state.
  this;
}

/// Asking for a new code.
final class ResendViewState({
  /// How long until a new code can be asked for; zero when it can be now.
  required final Duration availableIn,

  /// Call to ask for a new code. Does nothing while [availableIn] is not
  /// zero.
  required final VoidCallback onResend,
}) {
  /// Creates the view state.
  this;

  /// Whether a new code can be asked for now.
  bool get available => availableIn == Duration.zero;
}

/// The code input of an OTP step.
final class OtpViewState({
  /// The code. Owned by the flow; do not dispose.
  required final TextEditingController controller,

  /// The focus. Owned by the flow; do not dispose.
  required final FocusNode focusNode,

  /// The number of digits.
  required final int length,

  /// Why the code was sent (sign-up, sign-in challenge, reset), for the
  /// explanation text.
  required final OtpPurpose purpose,

  /// Where it went, for "we sent a code to …".
  required final String target,

  /// Formatters that keep the input to [length] digits.
  required final List<TextInputFormatter> inputFormatters,

  /// The error to show, or `null`.
  final FieldError? error,

  /// Whether the user can edit it.
  final bool enabled = true,

  /// Submits the code.
  required final VoidCallback submit,

  /// Asking for a new code, or `null` when it cannot be resent.
  final ResendViewState? resend,
}) {
  /// Creates the view state.
  this;
}
