import 'package:authopia/authopia.dart';
import 'package:material_ui/material_ui.dart';

/// A Material 3 skin. Every label and message lives here: the package only
/// hands over codes (field names, `FieldError`, `AuthFailure`, ...), so a
/// real app would read these strings from its localizations.
class MaterialAuthSkin implements AuthSkin {
  const MaterialAuthSkin();

  @override
  Widget layout(BuildContext context, AuthScreen screen) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ListView(
          padding: const EdgeInsets.all(24),
          shrinkWrap: true,
          children: [
            Text(_title(screen.step), style: theme.textTheme.headlineSmall),
            const SizedBox(height: 16),
            if (screen.notice case final notice?) ...[
              notice,
              const SizedBox(height: 16),
            ],
            for (final field in screen.fields) ...[
              field,
              const SizedBox(height: 12),
            ],
            if (screen.failure case final failure?) ...[
              failure,
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            screen.primary,
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.center, children: screen.links),
          ],
        ),
      ),
    );
  }

  @override
  Widget textField(BuildContext context, TextFieldViewState field) =>
      _TextInput(field: field, label: _label(field.name));

  @override
  Widget checkbox(BuildContext context, CheckboxViewState field) =>
      CheckboxListTile(
        value: field.value,
        onChanged: field.enabled
            ? (checked) => field.onChanged(checked ?? false)
            : null,
        title: Text(_label(field.name)),
        subtitle: _errorText(context, field.error),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      );

  @override
  Widget dateField(BuildContext context, DateFieldViewState field) => InkWell(
    onTap: field.enabled
        ? () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(field.value) ?? DateTime(2000),
              firstDate: DateTime(1900),
              lastDate: now,
            );
            if (picked != null) field.onChanged(_isoDate(picked));
          }
        : null,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: _label(field.name),
        errorText: _message(field.error),
        border: const OutlineInputBorder(),
        suffixIcon: const Icon(Icons.calendar_today),
      ),
      isEmpty: field.value.isEmpty,
      child: Text(field.value),
    ),
  );

  @override
  Widget choiceField(BuildContext context, ChoiceFieldViewState field) =>
      DropdownButtonFormField<String>(
        initialValue: field.value.isEmpty ? null : field.value,
        decoration: InputDecoration(
          labelText: _label(field.name),
          errorText: _message(field.error),
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final option in field.options)
            DropdownMenuItem(value: option, child: Text(_label(option))),
        ],
        onChanged: field.enabled
            ? (option) => field.onChanged(option ?? '')
            : null,
      );

  @override
  Widget otpInput(BuildContext context, OtpViewState otp) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('We sent a ${otp.length}-digit code to ${otp.target}.'),
      const SizedBox(height: 12),
      TextField(
        controller: otp.controller,
        focusNode: otp.focusNode,
        enabled: otp.enabled,
        autofocus: true,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: otp.inputFormatters,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(letterSpacing: 12),
        decoration: InputDecoration(
          errorText: _message(otp.error),
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => otp.submit(),
      ),
      if (otp.resend case final resend?)
        TextButton(
          onPressed: resend.available ? resend.onResend : null,
          child: Text(
            resend.available
                ? 'Send a new code'
                : 'New code in ${resend.availableIn.inSeconds}s',
          ),
        ),
    ],
  );

  @override
  Widget primaryAction(BuildContext context, ActionViewState action) =>
      FilledButton(
        onPressed: action.enabled ? action.onPressed : null,
        child: action.busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(switch (action.action) {
                AuthAction.signIn => 'Sign in',
                AuthAction.signUp => 'Create account',
                AuthAction.sendResetCode => 'Send code',
                AuthAction.verifyCode => 'Verify',
                AuthAction.setNewPassword => 'Save password',
              }),
      );

  @override
  Widget link(BuildContext context, LinkViewState link) => TextButton(
    onPressed: link.enabled ? link.onPressed : null,
    child: Text(switch (link.link) {
      AuthLink.createAccount => 'Create an account',
      AuthLink.forgotPassword => 'Forgot password?',
      AuthLink.signIn => 'I already have an account',
      AuthLink.back => 'Back',
    }),
  );

  @override
  Widget failure(BuildContext context, AuthFailure failure) => _Banner(
    color: Theme.of(context).colorScheme.errorContainer,
    text: switch (failure) {
      InvalidCredentials() => 'Wrong email or password.',
      AccountExists() => 'An account with this email already exists.',
      AccountNotVerified() => 'Please verify your email first.',
      WrongCode() => 'That code is not right.',
      CodeExpired() => 'That code has expired. Ask for a new one.',
      TooManyAttempts(:final retryAfter?) =>
        'Too many attempts. Try again in ${retryAfter.inSeconds}s.',
      TooManyAttempts() => 'Too many attempts. Try again later.',
      ServerFieldErrors() => 'Please fix the highlighted fields.',
      NetworkFailure() => 'No connection. Check your network.',
      ServerFailure() || UnexpectedResponse() => 'Something went wrong.',
      AppFailure(:final code) => 'Error: $code',
    },
  );

  @override
  Widget notice(BuildContext context, AuthNotice notice) => _Banner(
    color: Theme.of(context).colorScheme.secondaryContainer,
    text: switch (notice) {
      AuthNotice.accountCreated => 'Account created. You can sign in now.',
      AuthNotice.accountVerified => 'Email verified. You can sign in now.',
      AuthNotice.passwordChanged => 'Password changed. Sign in with it.',
      AuthNotice.codeSent => 'We sent you a new code.',
    },
  );

  static String _title(AuthStep<Object?> step) => switch (step) {
    SignInStep() => 'Welcome back',
    SignUpStep() => 'Create your account',
    ForgotPasswordStep() => 'Reset your password',
    OtpStep(purpose: VerifySignUp()) => 'Verify your email',
    OtpStep(purpose: SignInChallenge()) => 'Enter your code',
    OtpStep(purpose: ResetPassword()) => 'Check your email',
    NewPasswordStep() => 'Choose a new password',
    Authenticated() => '',
  };

  static String _label(String name) => switch (name) {
    'email' => 'Email',
    'password' => 'Password',
    'confirmPassword' => 'Confirm password',
    'firstName' => 'First name',
    'birthDate' => 'Date of birth',
    'gender' => 'Gender',
    'terms' => 'I accept the terms of use',
    'female' => 'Female',
    'male' => 'Male',
    _ => name,
  };

  /// Every error code, mapped to text. The switch is exhaustive: a new
  /// `FieldError` in a future version is a compile error here, not a blank
  /// message at runtime.
  static String? _message(FieldError? error) => switch (error) {
    null => null,
    Required() => 'Required.',
    TooShort(:final min) => 'At least $min characters.',
    TooLong(:final max) => 'At most $max characters.',
    PatternMismatch() => 'Invalid format.',
    InvalidEmail() => 'Enter a valid email.',
    InvalidPhone() => 'Enter a valid phone number.',
    InvalidEmailOrPhone() => 'Enter an email or a phone number.',
    InvalidChoice() => 'Pick one of the options.',
    MissingDigit() => 'Add a digit.',
    MissingUppercase() => 'Add an uppercase letter.',
    MissingLowercase() => 'Add a lowercase letter.',
    MissingSymbol() => 'Add a symbol.',
    MustMatch() => 'Does not match.',
    MustBeTrue() => 'Required.',
    InvalidDate() => 'Enter a valid date.',
    InvalidTime() => 'Enter a valid time.',
    InvalidDateTime() => 'Enter a valid date and time.',
    TooEarly(:final earliest) => 'Not before $earliest.',
    TooLate(:final latest) => 'Not after $latest.',
    DateInFuture() => 'Cannot be in the future.',
    TooYoung(:final minAge) => 'You must be at least $minAge.',
    MustBeBefore() => 'Must be earlier.',
    MustBeAfter() => 'Must be later.',
    InvalidOtpCode(:final length) => 'Enter the $length-digit code.',
    ServerMessage(:final text) => text,
    AppError(:final code) => code,
  };

  static Widget? _errorText(BuildContext context, FieldError? error) =>
      switch (_message(error)) {
        final text? => Text(
          text,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        null => null,
      };

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// A text field with a show/hide toggle for passwords.
class _TextInput extends StatefulWidget {
  const _TextInput({required this.field, required this.label});

  final TextFieldViewState field;
  final String label;

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late bool _hidden = widget.field.obscureText;

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    return TextField(
      controller: field.controller,
      focusNode: field.focusNode,
      enabled: field.enabled,
      keyboardType: field.keyboardType,
      autofillHints: field.autofillHints,
      obscureText: _hidden,
      textCapitalization: field.textCapitalization,
      textInputAction: field.textInputAction,
      inputFormatters: field.inputFormatters,
      onSubmitted: (_) => field.onSubmitted(),
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: MaterialAuthSkin._message(field.error),
        border: const OutlineInputBorder(),
        suffixIcon: field.obscureText
            ? IconButton(
                tooltip: _hidden ? 'Show' : 'Hide',
                icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : null,
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(padding: const EdgeInsets.all(12), child: Text(text)),
  );
}
