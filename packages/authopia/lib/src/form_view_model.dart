import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'field_presentation.dart';
import 'providers.dart';
import 'view_states.dart';

part 'form_view_model.g.dart';

/// What a form shows besides its text, which lives in controllers.
final class AuthFormState({
  /// Values of non-text fields (checkbox, date, choice), by name.
  final Map<String, String> values = const {},

  /// The error shown under each field, by name.
  final Map<String, FieldError> errors = const {},
}) {
  /// Creates a state.
  this;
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
@Riverpod(
  keepAlive: true,
  dependencies: [authEnvironment, fieldRules, AuthStateNotifier],
)
class AuthFormNotifier extends _$AuthFormNotifier {
  List<FieldSpec> _fields = const [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Set<String> _touched = {};
  Map<String, FieldError> _submitted = const {};

  /// The fields of the form, rule overrides applied.
  List<FieldSpec> get fields => _fields;

  @override
  AuthFormState build(AuthFormId form) {
    final env = ref.watch(authEnvironmentProvider);
    _fields = resolveFields(ref, env.config, form, watch: true);
    _touched.clear();
    _submitted = const {};
    _controllers.clear();
    _focusNodes.clear();

    for (final field in _fields) {
      if (textPresentation(field) == null) continue;
      final controller = TextEditingController();
      final focusNode = FocusNode(debugLabel: '${form.name}.${field.name}');
      controller.addListener(() => _edited(field.name));
      focusNode.addListener(() {
        if (!focusNode.hasFocus) _touch(field.name);
      });
      _controllers[field.name] = controller;
      _focusNodes[field.name] = focusNode;
    }
    ref.onDispose(() {
      for (final controller in _controllers.values) {
        controller.dispose();
      }
      for (final node in _focusNodes.values) {
        node.dispose();
      }
      _controllers.clear();
      _focusNodes.clear();
    });

    ref.listen(authStateProvider, (previous, next) => _onFlow(next));
    _prefill(ref.read(authStateProvider).step);

    return AuthFormState(
      values: {
        for (final field in _fields)
          if (textPresentation(field) == null) field.name: field.initialValue,
      },
    );
  }

  /// The controller of text field [name].
  TextEditingController controllerOf(String name) => _controllers[name]!;

  /// The focus node of text field [name].
  FocusNode focusNodeOf(String name) => _focusNodes[name]!;

  /// The raw input of every field, as the flow takes it.
  Map<String, String> get input => {
    for (final field in _fields)
      field.name:
          _controllers[field.name]?.text ??
          state.values[field.name] ??
          field.initialValue,
  };

  /// Sets the value of a non-text field (checkbox, date, choice).
  void setValue(String name, String value) {
    state = AuthFormState(
      values: {...state.values, name: value},
      errors: state.errors,
    );
    _touched.add(name);
    _edited(name);
  }

  /// Validates everything and submits the form to the flow.
  Future<void> submit() async {
    _touched.addAll(_fields.map((field) => field.name));
    _revalidate();
    await ref.read(authStateProvider.notifier).dispatch(.submit(input));
  }

  /// Moves focus to the text field after [name], or submits on the last.
  void next(String name) {
    final textFields = [
      for (final field in _fields)
        if (_focusNodes.containsKey(field.name)) field.name,
    ];
    final index = textFields.indexOf(name);
    if (index >= 0 && index < textFields.length - 1) {
      _focusNodes[textFields[index + 1]]!.requestFocus();
    } else {
      _focusNodes[name]?.unfocus();
      // Fire and forget: the result arrives through the flow state.
      submit().ignore();
    }
  }

  /// Whether [name] is the last text field (its keyboard action is "done").
  bool isLastTextField(String name) =>
      _fields.lastWhere((f) => _focusNodes.containsKey(f.name)).name == name;

  void _touch(String name) {
    if (!ref.mounted || !_touched.add(name)) return;
    _revalidate();
  }

  void _edited(String name) {
    if (!ref.mounted) return;
    if (_submitted.containsKey(name)) {
      _submitted = {..._submitted}..remove(name);
    }
    _revalidate();
  }

  void _revalidate() {
    final input = this.input;
    final canonical = FormSnapshot({
      for (final field in _fields)
        field.name: switch (field.parse(input[field.name]!)) {
          Parsed(:final value) => value,
          ParseFailed() => input[field.name]!,
        },
    });
    state = AuthFormState(
      values: state.values,
      errors: {
        for (final field in _fields)
          if (_touched.contains(field.name))
            field.name:
                ?(field.validate(input[field.name]!, canonical).error ??
                _submitted[field.name]),
      },
    );
  }

  void _onFlow(AuthState<Object?> flow) {
    if (!ref.mounted || flow.busy || !_isMyStep(flow.step)) return;
    _prefill(flow.step);
    if (flow.fieldErrors.isNotEmpty || _submitted.isNotEmpty) {
      _submitted = flow.fieldErrors;
      _touched.addAll(flow.fieldErrors.keys);
      _revalidate();
    }
  }

  void _prefill(AuthStep<Object?> step) {
    if (step case SignInStep(:final prefill?) when form == AuthFormId.signIn) {
      final identifier = _fields.whereType<IdentifierFieldSpec>().firstOrNull;
      if (identifier != null) _controllers[identifier.name]?.text = prefill;
    }
  }

  bool _isMyStep(AuthStep<Object?> step) => switch ((form, step)) {
    (AuthFormId.signIn, SignInStep()) ||
    (AuthFormId.signUp, SignUpStep()) ||
    (AuthFormId.forgotPassword, ForgotPasswordStep()) ||
    (AuthFormId.newPassword, NewPasswordStep()) => true,
    _ => false,
  };

  /// The view state of every field, for a skin or a builder.
  List<FieldViewState> fieldViews({required bool enabled}) => [
    for (final field in _fields) _view(field, enabled: enabled),
  ];

  FieldViewState _view(FieldSpec field, {required bool enabled}) {
    final error = state.errors[field.name];
    final value = state.values[field.name] ?? field.initialValue;
    if (textPresentation(field) case final presentation?) {
      final last = isLastTextField(field.name);
      return TextFieldViewState(
        field.name,
        spec: field,
        controller: _controllers[field.name]!,
        focusNode: _focusNodes[field.name]!,
        keyboardType: presentation.keyboardType,
        autofillHints: presentation.autofillHints,
        obscureText: presentation.obscureText,
        textCapitalization: presentation.textCapitalization,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: () => next(field.name),
        error: error,
        enabled: enabled,
      );
    }
    return switch (field) {
      CheckboxFieldSpec() => CheckboxViewState(
        field.name,
        spec: field,
        value: value == 'true',
        onChanged: (checked) => setValue(field.name, '$checked'),
        error: error,
        enabled: enabled,
      ),
      DateFieldSpec(:final mode) => DateFieldViewState(
        field.name,
        spec: field,
        mode: mode,
        value: value,
        onChanged: (iso) => setValue(field.name, iso),
        error: error,
        enabled: enabled,
      ),
      ChoiceFieldSpec(:final options) => ChoiceFieldViewState(
        field.name,
        spec: field,
        options: options,
        value: value,
        onChanged: (code) => setValue(field.name, code),
        error: error,
        enabled: enabled,
      ),
      IdentifierFieldSpec() ||
      TextFieldSpec() ||
      PasswordFieldSpec() ||
      ConfirmPasswordFieldSpec() => throw StateError('Unreachable'),
    };
  }
}
