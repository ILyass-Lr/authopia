import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';

/// Decides whether the user may leave [step] going back. Return `false` to
/// stay (for example after a "discard what you typed?" dialog).
typedef ConfirmBack = Future<bool> Function(
  BuildContext context,
  AuthStep<Object?> step,
);

/// Asks [confirm] before every "go back" below it: the back link, the
/// "already have an account" link and the system back button.
///
/// `AuthFlow(confirmBack:)` sets it up; add it yourself around builder
/// forms.
class AuthBackConfirmation extends InheritedWidget {
  /// Guards going back below [child] with [confirm].
  const AuthBackConfirmation({
    super.key,
    required this.confirm,
    required super.child,
  });

  /// The question to ask.
  final ConfirmBack confirm;

  /// The nearest confirmation, or `null` when going back needs none.
  static ConfirmBack? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AuthBackConfirmation>()?.confirm;

  /// Sends [event] (a "go back" event) to [auth], after the nearest
  /// confirmation agrees.
  static Future<void> goBack(
    BuildContext context,
    AuthController<Object?> auth,
    AuthEvent event,
  ) async {
    final confirm = maybeOf(context);
    if (confirm != null && !await confirm(context, auth.value.step)) return;
    await auth.dispatch(event);
  }

  @override
  bool updateShouldNotify(AuthBackConfirmation old) => confirm != old.confirm;
}
