import 'dart:async';

import 'package:authopia_core/authopia_core.dart';

/// A scripted answer to one call.
final class const Reply(
  /// The endpoint this reply answers.
  final AuthCall call, {

  /// The HTTP status.
  final int status = 200,

  /// The decoded JSON body.
  final Json? body,

  /// Response headers, with lowercase names.
  final Map<String, String> headers = const {},
}) {
  /// Creates a reply.
  this;

  @override
  String toString() =>
      'Reply(${call.name}, $status${body == null ? '' : ', $body'})';
}

/// Thrown by [RecordingTransport] for a call no reply was scripted for.
final class UnexpectedCallError(
  /// The request that had no reply.
  final TransportRequest request,
) extends Error {
  /// Creates the error.
  this;

  @override
  String toString() =>
      'UnexpectedCallError: ${request.call.name} was called but no reply '
      'was scripted for it.';
}

/// A fake [AuthTransport]: answers each call with the next reply scripted
/// for its endpoint, and records every request.
///
/// A call with nothing scripted throws an [UnexpectedCallError], so a test
/// also proves no other endpoint was hit.
///
/// ```dart
/// final transport = RecordingTransport()
///   ..reply(.signIn, body: {'token': 't'});
/// final machine = AuthMachine(config: config, transport: transport);
/// await machine.dispatch(.submit(input));
/// expect(transport.calls, [AuthCall.signIn]);
/// ```
final class RecordingTransport() implements AuthTransport {
  /// Creates a transport with nothing scripted.
  this;

  /// Every request sent, in order.
  final List<TransportRequest> requests = [];

  /// The cancel signal each request was sent with, in order.
  final List<CancelSignal?> signals = [];

  final Map<AuthCall, List<FutureOr<TransportResponse> Function()>> _replies =
      {};

  /// The endpoints called, in order.
  List<AuthCall> get calls => [for (final request in requests) request.call];

  /// The endpoints that still have scripted replies, once per reply.
  List<AuthCall> get pending => [
    for (final MapEntry(:key, :value) in _replies.entries)
      for (final _ in value) key,
  ];

  /// The body of the last request to [call].
  ///
  /// Throws a [StateError] if [call] was never made.
  Json bodyOf(AuthCall call) =>
      requests.lastWhere((request) => request.call == call).body;

  /// Answers the next call to [call] with [status], [body] and [headers].
  void reply(
    AuthCall call, {
    int status = 200,
    Json? body,
    Map<String, String> headers = const {},
  }) =>
      _queue(call).add(() => TransportResponse(status, body, headers: headers));

  /// Answers the next call to [reply]'s endpoint with it.
  void add(Reply reply) => this.reply(
    reply.call,
    status: reply.status,
    body: reply.body,
    headers: reply.headers,
  );

  /// Makes the next call to [call] fail with no response.
  void offline(AuthCall call) =>
      _queue(call)
          .add(() => throw TransportException('RecordingTransport: offline'));

  /// Keeps the next call to [call] pending until the returned completer
  /// completes (with a response, or with an error such as a
  /// [TransportException]).
  Completer<TransportResponse> hold(AuthCall call) {
    final completer = Completer<TransportResponse>();
    _queue(call).add(() => completer.future);
    return completer;
  }

  List<FutureOr<TransportResponse> Function()> _queue(AuthCall call) =>
      _replies.putIfAbsent(call, () => []);

  @override
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  }) async {
    requests.add(request);
    signals.add(cancel);
    final queue = _replies[request.call];
    if (queue == null || queue.isEmpty) throw UnexpectedCallError(request);
    final next = queue.removeAt(0);
    if (queue.isEmpty) _replies.remove(request.call);
    return next();
  }
}
