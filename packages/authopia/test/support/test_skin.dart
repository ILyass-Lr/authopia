import 'package:authopia/authopia.dart';
import 'package:material_ui/material_ui.dart';

/// A plain Material skin for widget tests. Tests may use Material; the
/// library may not.
///
/// Every part has a stable key: `step`, `field:<name>`, `choice:<name>:<code>`,
/// `otp`, `resend`, `action`, `link:<name>`, `failure`, `notice`.
class TestSkin implements AuthSkin {
  /// The date a tap on a date field picks.
  String dateToPick = '1990-05-17';

  @override
  Widget layout(BuildContext context, AuthScreen screen) => ListView(
    children: [
      Text(_title(screen.step), key: const Key('step')),
      ?screen.notice,
      ...screen.fields,
      ?screen.failure,
      screen.primary,
      ...screen.links,
    ],
  );

  @override
  Widget textField(BuildContext context, TextFieldViewState field) => TextField(
    key: Key('field:${field.name}'),
    controller: field.controller,
    focusNode: field.focusNode,
    keyboardType: field.keyboardType,
    autofillHints: field.autofillHints,
    obscureText: field.obscureText,
    textCapitalization: field.textCapitalization,
    textInputAction: field.textInputAction,
    inputFormatters: field.inputFormatters,
    onSubmitted: (_) => field.onSubmitted(),
    enabled: field.enabled,
    decoration: InputDecoration(
      labelText: field.name,
      errorText: field.error?.toString(),
    ),
  );

  @override
  Widget checkbox(BuildContext context, CheckboxViewState field) =>
      CheckboxListTile(
        key: Key('field:${field.name}'),
        value: field.value,
        onChanged: field.enabled
            ? (checked) => field.onChanged(checked ?? false)
            : null,
        title: Text(field.name),
        subtitle: _error(field.error),
      );

  @override
  Widget dateField(BuildContext context, DateFieldViewState field) => ListTile(
    key: Key('field:${field.name}'),
    title: Text(field.value.isEmpty ? field.name : field.value),
    subtitle: _error(field.error),
    onTap: field.enabled ? () => field.onChanged(dateToPick) : null,
  );

  @override
  Widget choiceField(BuildContext context, ChoiceFieldViewState field) =>
      Column(
        key: Key('field:${field.name}'),
        children: [
          for (final option in field.options)
            TextButton(
              key: Key('choice:${field.name}:$option'),
              onPressed: field.enabled ? () => field.onChanged(option) : null,
              child: Text(option == field.value ? '[$option]' : option),
            ),
          ?_error(field.error),
        ],
      );

  @override
  Widget otpInput(BuildContext context, OtpViewState otp) => Column(
    children: [
      Text('sent to ${otp.target}'),
      TextField(
        key: const Key('otp'),
        controller: otp.controller,
        focusNode: otp.focusNode,
        keyboardType: TextInputType.number,
        inputFormatters: otp.inputFormatters,
        enabled: otp.enabled,
        decoration: InputDecoration(errorText: otp.error?.toString()),
      ),
      if (otp.resend case final resend?)
        TextButton(
          key: const Key('resend'),
          onPressed: resend.available ? resend.onResend : null,
          child: Text(
            resend.available
                ? 'resend'
                : 'resend in ${resend.availableIn.inSeconds}s',
          ),
        ),
    ],
  );

  @override
  Widget primaryAction(BuildContext context, ActionViewState action) =>
      ElevatedButton(
        key: const Key('action'),
        onPressed: action.enabled ? action.onPressed : null,
        child: Text(action.busy ? 'busy' : action.action.name),
      );

  @override
  Widget link(BuildContext context, LinkViewState link) => TextButton(
    key: Key('link:${link.link.name}'),
    onPressed: link.enabled ? link.onPressed : null,
    child: Text(link.link.name),
  );

  @override
  Widget failure(BuildContext context, AuthFailure failure) =>
      Text('$failure', key: const Key('failure'));

  @override
  Widget notice(BuildContext context, AuthNotice notice) =>
      Text(notice.name, key: const Key('notice'));

  static Widget? _error(FieldError? error) =>
      error == null ? null : Text('$error');

  static String _title(AuthStep<Object?> step) => switch (step) {
    SignInStep() => 'signIn',
    SignUpStep() => 'signUp',
    ForgotPasswordStep() => 'forgotPassword',
    OtpStep(:final purpose) => 'otp:${purpose.runtimeType}',
    NewPasswordStep() => 'newPassword',
    Authenticated() => 'authenticated',
  };
}
