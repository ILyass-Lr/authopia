import 'dart:async';

import 'package:authopia_core/authopia_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'providers.dart';
import 'view_states.dart';

part 'otp_view_model.g.dart';

/// The code input's own state: the time, for the resend countdown.
final class OtpInputState({
  /// The current time, refreshed every second while a countdown runs.
  required final DateTime now,
}) {
  /// Creates a state.
  this;
}

/// The view model of the code step (`otpProvider`): its controller and
/// focus, auto-submit when the code is complete, and the resend countdown.
///
/// Disposed when the code step is no longer shown, which also stops the
/// countdown timer; a later code step starts with an empty input.
@Riverpod(dependencies: [authEnvironment, AuthStateNotifier])
class OtpNotifier extends _$OtpNotifier {
  // Created in build: Riverpod reuses this instance when build runs again,
  // after running the previous build's onDispose.
  late TextEditingController _controller;
  late FocusNode _focusNode;
  Timer? _ticker;
  OtpPurpose? _purpose;

  @override
  OtpInputState build() {
    final env = ref.watch(authEnvironmentProvider);
    _controller = TextEditingController();
    _focusNode = FocusNode(debugLabel: 'otp');
    _purpose = null;
    _controller.addListener(() => _onChanged(env));
    ref.onDispose(() {
      _ticker?.cancel();
      _controller.dispose();
      _focusNode.dispose();
    });
    ref.listen(authStateProvider, (_, next) => _onFlow(next.step, env));
    _onFlow(ref.read(authStateProvider).step, env, inBuild: true);
    return OtpInputState(now: env.clock());
  }

  /// The view state for [step], or `null` when the flow is elsewhere.
  OtpViewState? view(AuthState<Object?> flow) {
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
  Future<void> submit() => ref
      .read(authStateProvider.notifier)
      .dispatch(.submitCode(_controller.text));

  /// Asks for a new code.
  Future<void> resend() =>
      ref.read(authStateProvider.notifier).dispatch(const .resendCode());

  Duration _remaining(DateTime availableAt) {
    final left = availableAt.difference(state.now);
    return left.isNegative ? Duration.zero : left;
  }

  void _onChanged(AuthEnvironment env) {
    if (!ref.mounted || !env.autoSubmitCode) return;
    final flow = ref.read(authStateProvider);
    if (flow.step case OtpStep(:final length)
        when !flow.busy && _controller.text.length == length) {
      submit().ignore();
    }
  }

  void _onFlow(
    AuthStep<Object?> step,
    AuthEnvironment env, {
    bool inBuild = false,
  }) {
    if (step case OtpStep(:final purpose, :final resendAvailableAt)) {
      if (purpose != _purpose) {
        // A new code for something else: start empty.
        _purpose = purpose;
        _controller.clear();
      }
      _startCountdown(resendAvailableAt, env, tickNow: !inBuild);
    } else {
      _purpose = null;
      _ticker?.cancel();
    }
  }

  void _startCountdown(
    DateTime? availableAt,
    AuthEnvironment env, {
    required bool tickNow,
  }) {
    _ticker?.cancel();
    if (availableAt == null) return;
    void tick() {
      if (!ref.mounted) return;
      state = OtpInputState(now: env.clock());
      if (!env.clock().isBefore(availableAt)) _ticker?.cancel();
    }

    // From build, the state does not exist yet; build returns a fresh one.
    if (tickNow) tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }
}
