import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'auth_scope.dart';
import 'auth_skin.dart';
import 'back_confirmation.dart';
import 'form_controller.dart';
import 'view_states.dart';

/// Everything a custom form layout needs, from a form's `builder`.
final class AuthFormView(
  /// The step being shown.
  final AuthStep<Object?> step, {

  /// The fields, in order. Switch on them to draw each kind.
  required final List<FieldViewState> fields,

  /// The main button.
  required final ActionViewState action,

  /// Secondary navigation.
  required final List<LinkViewState> links,

  /// Why the last call failed.
  final AuthFailure? failure,

  /// A one-off message.
  final AuthNotice? notice,
}) {
  /// Creates the view.
  this;

  /// Whether a call is in flight.
  bool get busy => action.busy;

  /// The field named [name].
  FieldViewState field(String name) =>
      fields.firstWhere((field) => field.name == name);
}

/// Everything a custom code screen needs, from `OtpForm.builder`.
final class OtpView(
  /// The step being shown.
  final OtpStep step, {

  /// The code input.
  required final OtpViewState otp,

  /// The main button.
  required final ActionViewState action,

  /// Secondary navigation.
  required final List<LinkViewState> links,

  /// Why the last call failed.
  final AuthFailure? failure,

  /// A one-off message.
  final AuthNotice? notice,
}) {
  /// Creates the view.
  this;
}

/// Builds a custom layout for a form.
typedef AuthFormBuilder = Widget Function(
  BuildContext context,
  AuthFormView view,
);

/// Builds a custom layout for the code step.
typedef OtpFormBuilder = Widget Function(BuildContext context, OtpView view);

/// A form drawn by a skin, or by a builder for a custom layout. Use inside
/// an `AuthScope` (or `AuthFlow`).
abstract class AuthFormWidget extends StatelessWidget {
  /// Creates the form with exactly one of [skin] and [builder].
  const AuthFormWidget({super.key, this.skin, this.builder})
    : assert((skin == null) != (builder == null), 'Give a skin or a builder');

  /// Draws the form, unless [builder] is given.
  final AuthSkin? skin;

  /// Draws the form instead of a skin.
  final AuthFormBuilder? builder;

  /// Which form this is.
  AuthFormId get form;

  /// The main button of this form.
  AuthAction get action;

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final model = auth.form(form);
    return ListenableBuilder(
      listenable: Listenable.merge([auth, model]),
      builder: (context, _) => _build(context, auth, model),
    );
  }

  Widget _build(
    BuildContext context,
    AuthController<Object?> auth,
    AuthFormController model,
  ) {
    final flow = auth.value;
    final config = auth.config;
    final current = switch ((form, flow.step)) {
      (AuthFormId.signIn, SignInStep()) ||
      (AuthFormId.signUp, SignUpStep()) ||
      (AuthFormId.forgotPassword, ForgotPasswordStep()) ||
      (AuthFormId.newPassword, NewPasswordStep()) => true,
      _ => false,
    };
    void dispatch(AuthEvent event) => auth.dispatch(event).ignore();

    final view = AuthFormView(
      flow.step,
      fields: model.fieldViews(enabled: !flow.busy),
      action: ActionViewState(
        action,
        busy: flow.busy,
        enabled: !flow.busy,
        onPressed: () => model.submit().ignore(),
      ),
      links: [
        for (final link in _links(form, config))
          LinkViewState(
            link,
            enabled: true,
            onPressed: () => switch (link) {
              AuthLink.createAccount => dispatch(const .goToSignUp()),
              AuthLink.forgotPassword => dispatch(const .goToForgotPassword()),
              // Leaving the current form: ask first when the app wants to.
              AuthLink.signIn => AuthBackConfirmation.goBack(
                context,
                auth,
                const .goToSignIn(),
              ).ignore(),
              AuthLink.back => AuthBackConfirmation.goBack(
                context,
                auth,
                const .back(),
              ).ignore(),
            },
          ),
      ],
      // Under a code overlay, the failure is the code step's, not ours.
      failure: current ? flow.failure : null,
      notice: current ? flow.notice : null,
    );
    if (builder case final builder?) return builder(context, view);
    final skin = this.skin!;
    final fields = {
      for (final field in view.fields)
        field.name: skinField(context, skin, field),
    };
    final links = {
      for (final link in view.links) link.link: skin.link(context, link),
    };
    return skin.layout(
      context,
      AuthScreen(
        flow.step,
        fields: [...fields.values],
        namedFields: fields,
        primary: skin.primaryAction(context, view.action),
        links: [...links.values],
        namedLinks: links,
        busy: flow.busy,
        failure: switch (view.failure) {
          final failure? => skin.failure(context, failure),
          null => null,
        },
        notice: switch (view.notice) {
          final notice? => skin.notice(context, notice),
          null => null,
        },
      ),
    );
  }

  static List<AuthLink> _links(AuthFormId form, AuthConfig<Object?> config) =>
      switch (form) {
        AuthFormId.signIn => [
          if (config.signUp != null) AuthLink.createAccount,
          if (config.forgotPassword is OtpForgotPassword)
            AuthLink.forgotPassword,
        ],
        AuthFormId.signUp => [AuthLink.signIn],
        AuthFormId.forgotPassword => [AuthLink.back],
        AuthFormId.newPassword => [AuthLink.back],
      };
}

/// The sign-in form.
class SignInForm extends AuthFormWidget {
  /// Draws the form with [skin].
  const SignInForm({super.key, required AuthSkin super.skin});

  /// Draws the form with [builder].
  const SignInForm.builder(AuthFormBuilder builder, {super.key})
    : super(builder: builder);

  @override
  AuthFormId get form => AuthFormId.signIn;

  @override
  AuthAction get action => AuthAction.signIn;
}

/// The sign-up form.
class SignUpForm extends AuthFormWidget {
  /// Draws the form with [skin].
  const SignUpForm({super.key, required AuthSkin super.skin});

  /// Draws the form with [builder].
  const SignUpForm.builder(AuthFormBuilder builder, {super.key})
    : super(builder: builder);

  @override
  AuthFormId get form => AuthFormId.signUp;

  @override
  AuthAction get action => AuthAction.signUp;
}

/// The form asking whose password to reset.
class ForgotPasswordForm extends AuthFormWidget {
  /// Draws the form with [skin].
  const ForgotPasswordForm({super.key, required AuthSkin super.skin});

  /// Draws the form with [builder].
  const ForgotPasswordForm.builder(AuthFormBuilder builder, {super.key})
    : super(builder: builder);

  @override
  AuthFormId get form => AuthFormId.forgotPassword;

  @override
  AuthAction get action => AuthAction.sendResetCode;
}

/// The new-password form, after a reset code.
class NewPasswordForm extends AuthFormWidget {
  /// Draws the form with [skin].
  const NewPasswordForm({super.key, required AuthSkin super.skin});

  /// Draws the form with [builder].
  const NewPasswordForm.builder(AuthFormBuilder builder, {super.key})
    : super(builder: builder);

  @override
  AuthFormId get form => AuthFormId.newPassword;

  @override
  AuthAction get action => AuthAction.setNewPassword;
}

/// The code step. Use inside an `AuthScope` (or `AuthFlow`).
class OtpForm extends StatelessWidget {
  /// Draws the step with [skin].
  const OtpForm({super.key, required AuthSkin this.skin}) : builder = null;

  /// Draws the step with [builder].
  const OtpForm.builder(OtpFormBuilder this.builder, {super.key}) : skin = null;

  /// Draws the step, unless [builder] is given.
  final AuthSkin? skin;

  /// Draws the step instead of a skin.
  final OtpFormBuilder? builder;

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([auth, auth.otp]),
      builder: (context, _) => _build(context, auth),
    );
  }

  Widget _build(BuildContext context, AuthController<Object?> auth) {
    final flow = auth.value;
    final otp = auth.otp.view();
    final step = flow.step;
    if (otp == null || step is! OtpStep) return const SizedBox.shrink();

    final view = OtpView(
      step,
      otp: otp,
      action: ActionViewState(
        AuthAction.verifyCode,
        busy: flow.busy,
        enabled: !flow.busy,
        onPressed: otp.submit,
      ),
      links: [
        LinkViewState(
          AuthLink.back,
          onPressed: () => AuthBackConfirmation.goBack(
            context,
            auth,
            const .back(),
          ).ignore(),
        ),
      ],
      failure: flow.failure,
      notice: flow.notice,
    );
    if (builder case final builder?) return builder(context, view);
    final skin = this.skin!;
    final links = {
      for (final link in view.links) link.link: skin.link(context, link),
    };
    return skin.layout(
      context,
      AuthScreen(
        step,
        fields: [skin.otpInput(context, otp)],
        primary: skin.primaryAction(context, view.action),
        links: [...links.values],
        namedLinks: links,
        busy: flow.busy,
        failure: switch (view.failure) {
          final failure? => skin.failure(context, failure),
          null => null,
        },
        notice: switch (view.notice) {
          final notice? => skin.notice(context, notice),
          null => null,
        },
      ),
    );
  }
}
