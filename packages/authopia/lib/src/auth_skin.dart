import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'view_states.dart';

/// The parts of one auth screen, for [AuthSkin.layout] to arrange.
final class AuthScreen(
  /// The step being shown, for titles and explanations.
  final AuthStep<Object?> step, {

  /// The inputs, in order (fields, or the code input).
  required final List<Widget> fields,

  /// The main button.
  required final Widget primary,

  /// Secondary navigation (create account, forgot password, back).
  final List<Widget> links = const [],

  /// Why the last call failed, if it did.
  final Widget? failure,

  /// A one-off message (code sent, password changed), if any.
  final Widget? notice,

  /// [fields] by field name, for layouts that place some of them apart
  /// (a remember-me box next to the forgot-password link).
  final Map<String, Widget> namedFields = const {},

  /// [links] by kind.
  final Map<AuthLink, Widget> namedLinks = const {},

  /// Whether a call is in flight (inputs and actions are disabled).
  final bool busy = false,
}) {
  /// Creates the screen parts.
  this;

  /// The field named [name], or `null` if this screen has none.
  Widget? field(String name) => namedFields[name];

  /// The [kind] link, or `null` if this screen has none.
  Widget? link(AuthLink kind) => namedLinks[kind];
}

/// How the auth flows look. The package draws nothing itself: an app
/// implements this with its own widgets (Material, Cupertino or custom)
/// and maps every enum and error code to localized text.
///
/// Missing a method is a compile error, so a new kind of input cannot be
/// forgotten.
abstract interface class AuthSkin {
  /// Arranges one screen: title, inputs, button, links, messages.
  Widget layout(BuildContext context, AuthScreen screen);

  /// A text input (identifier, free text, password, confirmation).
  Widget textField(BuildContext context, TextFieldViewState field);

  /// A checkbox.
  Widget checkbox(BuildContext context, CheckboxViewState field);

  /// A date, time or date-time input.
  Widget dateField(BuildContext context, DateFieldViewState field);

  /// A choice among fixed options.
  Widget choiceField(BuildContext context, ChoiceFieldViewState field);

  /// The code input of an OTP step, with its resend control.
  Widget otpInput(BuildContext context, OtpViewState otp);

  /// The main button.
  Widget primaryAction(BuildContext context, ActionViewState action);

  /// A secondary navigation.
  Widget link(BuildContext context, LinkViewState link);

  /// Why the last call failed.
  Widget failure(BuildContext context, AuthFailure failure);

  /// A one-off message.
  Widget notice(BuildContext context, AuthNotice notice);
}

/// Draws [field] with the matching method of [skin].
Widget skinField(BuildContext context, AuthSkin skin, FieldViewState field) =>
    switch (field) {
      final TextFieldViewState text => skin.textField(context, text),
      final CheckboxViewState checkbox => skin.checkbox(context, checkbox),
      final DateFieldViewState date => skin.dateField(context, date),
      final ChoiceFieldViewState choice => skin.choiceField(context, choice),
    };
