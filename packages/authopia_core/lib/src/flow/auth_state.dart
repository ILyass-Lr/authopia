import 'package:collection/collection.dart';

import '../validation/field_error.dart';
import 'auth_failure.dart';
import 'auth_step.dart';

/// Everything the view needs to render the flow.
///
/// [failure], [fieldErrors] and [notice] describe the last event only:
/// the next event that does something clears them.
final class const AuthState<S>(
  /// The current step.
  final AuthStep<S> step, {

  /// Whether a call is in flight.
  final bool busy = false,

  /// Why the last call failed.
  final AuthFailure? failure,

  /// Errors to show under fields, from local validation or the server.
  final Map<String, FieldError> fieldErrors = const {},

  /// A one-off message for the user.
  final AuthNotice? notice,
}) {
  /// Creates a state.
  this;

  @override
  bool operator ==(Object other) =>
      other is AuthState &&
      other.step == step &&
      other.busy == busy &&
      other.failure == failure &&
      const MapEquality<String, FieldError>().equals(
        other.fieldErrors,
        fieldErrors,
      ) &&
      other.notice == notice;

  @override
  int get hashCode => Object.hash(
    step,
    busy,
    failure,
    const MapEquality<String, FieldError>().hash(fieldErrors),
    notice,
  );

  @override
  String toString() {
    final details = [
      '$step',
      if (busy) 'busy',
      if (failure != null) 'failure: $failure',
      if (fieldErrors.isNotEmpty) 'fieldErrors: $fieldErrors',
      if (notice != null) 'notice: ${notice!.name}',
    ];
    return 'AuthState(${details.join(', ')})';
  }
}
