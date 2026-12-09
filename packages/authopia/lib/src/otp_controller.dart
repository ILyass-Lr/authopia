import 'dart:async';

import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'auth_controller.dart';
import 'view_states.dart';

/// Drives the code input: its controller and focus, auto-submit when the
/// code is complete, and the resend countdown.
///
/// The countdown only runs while the flow is on a code step. A code for a
/// new purpose starts with an empty input. Get it from [AuthController.otp];
/// the auth controller disposes it.
class OtpController extends ChangeNotifier {
  /// Creates the controller. Use [AuthController.otp].
  OtpController(this._auth) {
    _controller.addListener(_onChanged);
    _auth.addListener(_onFlow);
    _onFlow();
  }

  final AuthController<Object?> _auth;
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'otp');
  Timer? _ticker;
  OtpPurpose? _purpose;
  late DateTime _now = _auth.clock();

  /// The view state of the current code step, or `null` when the flow is
  /// elsewhere.
  OtpViewState? view() {
    final flow = _auth.value;
    if (flow.step case final OtpStep step) {
      final availableAt = step.resendAvailableAt;
      return OtpViewState(
        controller: _controller,
        focusNode: _focusNode,
        length: step.length,
        purpose: step.purpose,
        target: step.target,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(step.length),
        ],
        error: flow.fieldErrors['code'],
        enabled: !flow.busy,
        submit: submit,
        resend: availableAt == null
            ? null
            : ResendViewState(
                availableIn: _remaining(availableAt),
                onResend: resend,
              ),
      );
    }
    return null;
  }

  /// Submits the code.
  Future<void> submit() => _auth.dispatch(.submitCode(_controller.text));

  /// Asks for a new code.
  Future<void> resend() => _auth.dispatch(const .resendCode());

  Duration _remaining(DateTime availableAt) {
    final left = availableAt.difference(_now);
    return left.isNegative ? Duration.zero : left;
  }

  void _onChanged() {
    if (!_auth.autoSubmitCode) return;
    final flow = _auth.value;
    if (flow.step case OtpStep(:final length)
        when !flow.busy && _controller.text.length == length) {
      submit().ignore();
    }
  }

  void _onFlow() {
    if (_auth.value.step case OtpStep(
      :final purpose,
      :final resendAvailableAt,
    )) {
      if (purpose != _purpose) {
        // A new code for something else: start empty.
        _purpose = purpose;
        _controller.clear();
      }
      _startCountdown(resendAvailableAt);
    } else {
      _purpose = null;
      _ticker?.cancel();
    }
  }

  void _startCountdown(DateTime? availableAt) {
    _ticker?.cancel();
    _now = _auth.clock();
    if (availableAt == null || !_now.isBefore(availableAt)) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _now = _auth.clock();
      if (!_now.isBefore(availableAt)) _ticker?.cancel();
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _auth.removeListener(_onFlow);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
