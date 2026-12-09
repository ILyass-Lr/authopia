import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'field_presentation.dart';
import 'view_states.dart';

/// Drives one form: controllers and focus for text fields, values for the
/// others, and when to show which error.
///
/// Errors show once a field has lost focus (or after a submit), then update
/// as the user types. Errors from the last submit (including the server's)
/// stay until their field is edited.
///
/// Get one from [AuthController.form]; the auth controller disposes it.
class AuthFormController extends ChangeNotifier {
  /// Creates the controller of [form]. Use [AuthController.form].
  AuthFormController(this._auth, this.form) {
    _fields = _auth.fieldsFor(form);
    _syncInputs();
    for (final field in _fields) {
      if (_auth.initialValues[(form: form, field: field.name)]
          case final value?) {
        if (_controllers[field.name] case final controller?) {
          controller.text = value;
        } else {
          _values[field.name] = value;
        }
      }
    }
    _auth.addListener(_onFlow);
    _prefill(_auth.value.step);
  }

  final AuthController<Object?> _auth;

  /// The form this controller drives.
  final AuthFormId form;

  List<FieldSpec> _fields = const [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, String> _values = {};
  final Set<String> _touched = {};
  Map<String, FieldError> _submitted = const {};
  Map<String, FieldError> _errors = const {};

  /// The fields of the form, rule overrides applied.
  List<FieldSpec> get fields => _fields;

  /// The error shown under each field, by name.
  Map<String, FieldError> get errors => _errors;

  /// The raw input of every field, as the flow takes it.
  Map<String, String> get input => {
    for (final field in _fields)
      field.name:
          _controllers[field.name]?.text ??
          _values[field.name] ??
          field.initialValue,
  };

  /// The controller of text field [name].
  TextEditingController controllerOf(String name) => _controllers[name]!;

  /// The focus node of text field [name].
  FocusNode focusNodeOf(String name) => _focusNodes[name]!;

  /// Sets the value of a non-text field (checkbox, date, choice).
  void setValue(String name, String value) {
    _values[name] = value;
    _touched.add(name);
    _edited(name);
  }

  /// Validates everything and submits the form to the flow.
  Future<void> submit() async {
    _touched.addAll(_fields.map((field) => field.name));
    _revalidate();
    await _auth.dispatch(.submit(input));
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

  /// Re-reads the fields after the rule overrides changed. Entered values
  /// are kept.
  void refreshFields() {
    _fields = _auth.fieldsFor(form);
    _syncInputs();
    _revalidate();
  }

  /// The view state of every field, for a skin or a builder.
  List<FieldViewState> fieldViews({required bool enabled}) => [
    for (final field in _fields) _view(field, enabled: enabled),
  ];

  void _syncInputs() {
    final names = {for (final field in _fields) field.name};
    for (final name in [..._controllers.keys]) {
      if (names.contains(name)) continue;
      _controllers.remove(name)!.dispose();
      _focusNodes.remove(name)!.dispose();
    }
    for (final field in _fields) {
      if (textPresentation(field) == null) {
        _values.putIfAbsent(field.name, () => field.initialValue);
        continue;
      }
      if (_controllers.containsKey(field.name)) continue;
      final controller = TextEditingController();
      final focusNode = FocusNode(debugLabel: '${form.name}.${field.name}');
      controller.addListener(() => _edited(field.name));
      focusNode.addListener(() {
        if (!focusNode.hasFocus) _touch(field.name);
      });
      _controllers[field.name] = controller;
      _focusNodes[field.name] = focusNode;
    }
  }

  void _touch(String name) {
    if (_touched.add(name)) _revalidate();
  }

  void _edited(String name) {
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
    _errors = {
      for (final field in _fields)
        if (_touched.contains(field.name))
          field.name:
              ?(field.validate(input[field.name]!, canonical).error ??
              _submitted[field.name]),
    };
    notifyListeners();
  }

  void _onFlow() {
    final flow = _auth.value;
    if (flow.busy || !_isMyStep(flow.step)) return;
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

  bool _isLastTextField(String name) =>
      _fields.lastWhere((f) => _focusNodes.containsKey(f.name)).name == name;

  FieldViewState _view(FieldSpec field, {required bool enabled}) {
    final error = _errors[field.name];
    final value = _values[field.name] ?? field.initialValue;
    if (textPresentation(field) case final presentation?) {
      return TextFieldViewState(
        field.name,
        spec: field,
        controller: _controllers[field.name]!,
        focusNode: _focusNodes[field.name]!,
        keyboardType: presentation.keyboardType,
        autofillHints: presentation.autofillHints,
        obscureText: presentation.obscureText,
        textCapitalization: presentation.textCapitalization,
        textInputAction: _isLastTextField(field.name)
            ? TextInputAction.done
            : TextInputAction.next,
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

  @override
  void dispose() {
    _auth.removeListener(_onFlow);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }
}
