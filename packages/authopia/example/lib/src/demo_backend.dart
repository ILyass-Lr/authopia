import 'dart:async';

import 'package:authopia/authopia.dart';
import 'package:flutter/foundation.dart';

/// The session the demo backend hands out.
class DemoSession {
  const DemoSession(this.token, this.email);

  factory DemoSession.fromJson(Json json) =>
      DemoSession(json['token']! as String, json['email']! as String);

  final String token;
  final String email;
}

/// An in-memory backend that behaves like a typical REST auth API, so the
/// example runs with no server. It is also an example of an
/// [AuthTransport]: anything that turns a [TransportRequest] into a
/// [TransportResponse] can back the flows.
///
/// - `demo@example.com` / `Str0ng!pass` is a verified account.
/// - Every code is `123456`.
/// - Errors come as body codes (`{"error": "invalid_credentials"}`) or,
///   for sign-up, Laravel-style field text (`errors.email: [...]`); the
///   config's failure mapper reads both.
class DemoBackend implements AuthTransport {
  DemoBackend({this.latency = const Duration(milliseconds: 600)});

  /// How long each call takes, to show busy states.
  final Duration latency;

  static const demoEmail = 'demo@example.com';
  static const demoPassword = 'Str0ng!pass';
  static const demoCode = '123456';

  final Map<String, _Account> _accounts = {
    demoEmail: _Account(demoPassword, verified: true),
  };
  final Map<String, String> _resetTokens = {};
  var _issued = 0;

  @override
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  }) async {
    await Future.any([Future<void>.delayed(latency), ?cancel?.whenCancelled]);
    if (cancel?.isCancelled ?? false) {
      throw TransportException('Cancelled by the flow');
    }
    final body = request.body;
    final email = (body['email'] as String?)?.toLowerCase() ?? '';
    debugPrint('DemoBackend ← ${request.call.name} $body');
    return switch (request.url.path) {
      '/api/login' => _signIn(email, body['password'] as String?),
      '/api/register' => _register(email, body['password']! as String),
      '/api/verify' => _verify(email, body['code'] as String?),
      // Always "sent": a real API must not reveal which emails exist.
      '/api/verify/resend' || '/api/password/forgot' => _ok(),
      '/api/password/verify' => _verifyReset(email, body['code'] as String?),
      '/api/password/reset' => _reset(body),
      _ => const TransportResponse(404, {'error': 'not_found'}),
    };
  }

  TransportResponse _signIn(String email, String? password) =>
      switch (_accounts[email]) {
        final account? when account.password == password =>
          account.verified
              ? _session(email)
              : const TransportResponse(403, {'error': 'not_verified'}),
        _ => const TransportResponse(401, {'error': 'invalid_credentials'}),
      };

  TransportResponse _register(String email, String password) {
    if (_accounts.containsKey(email)) {
      return const TransportResponse(422, {
        'message': 'The given data was invalid.',
        'errors': {
          'email': ['This email is already registered.'],
        },
      });
    }
    _accounts[email] = _Account(password, verified: false);
    return const TransportResponse(201, {});
  }

  TransportResponse _verify(String email, String? code) {
    final account = _accounts[email];
    if (account == null || code != demoCode) return _wrongCode();
    account.verified = true;
    return _session(email);
  }

  TransportResponse _verifyReset(String email, String? code) {
    if (code != demoCode) return _wrongCode();
    final token = 'reset-${++_issued}';
    _resetTokens[token] = email;
    return TransportResponse(200, {'reset_token': token});
  }

  TransportResponse _reset(Json body) {
    final email = _resetTokens.remove(body['token']);
    final account = _accounts[email];
    if (account == null) return _wrongCode();
    account.password = body['password']! as String;
    return _ok();
  }

  TransportResponse _session(String email) =>
      TransportResponse(200, {'token': 'session-${++_issued}', 'email': email});

  static TransportResponse _ok() => const TransportResponse(200, {});

  static TransportResponse _wrongCode() =>
      const TransportResponse(400, {'error': 'wrong_code'});
}

class _Account {
  _Account(this.password, {required this.verified});

  String password;
  bool verified;
}
