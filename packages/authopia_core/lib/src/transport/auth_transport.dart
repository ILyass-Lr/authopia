import 'dart:async';

import '../config/auth_endpoints.dart';
import '../config/endpoint.dart';

/// One HTTP call the auth flow wants made.
final class const TransportRequest(
  /// Which endpoint this is.
  final AuthCall call,

  /// The HTTP method.
  final HttpMethod method,

  /// The full URL: base URL plus endpoint path.
  final Uri url,

  /// The body built by the endpoint's `body` mapper. Sent as JSON for
  /// POST/PUT/PATCH, as query parameters for GET/DELETE.
  final Json body, {

  /// Headers built by the endpoint's `headers` mapper.
  final Map<String, String> headers = const {},
}) {
  /// Creates a request.
  this;

  @override
  String toString() =>
      'TransportRequest(${call.name}: ${method.name.toUpperCase()} $url)';
}

/// What the backend answered.
final class const TransportResponse(
  /// The HTTP status code.
  final int statusCode,

  /// The decoded body, or `null` when it is empty or not a JSON object.
  final Json? body, {

  /// The response headers, with lowercase names.
  final Map<String, String> headers = const {},
}) {
  /// Creates a response.
  this;

  /// Whether the status is 2xx.
  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  @override
  String toString() => 'TransportResponse($statusCode, $body)';
}

/// Thrown by an [AuthTransport] when no response arrived (no connection,
/// timeout). The flow reports it as a network failure.
final class TransportException(
  /// The underlying error.
  final Object cause,
) implements Exception {
  /// Creates the exception.
  this;

  @override
  String toString() => 'TransportException: $cause';
}

/// Tells a transport the flow no longer wants a call's response (the user
/// went back, or the flow was restarted or disposed).
///
/// Transports should abort the request. One that ignores the signal is
/// still correct: the flow drops a late response either way.
final class CancelSignal() {
  /// Creates a signal that is not cancelled yet.
  this;

  final Completer<void> _cancelled = Completer<void>();

  /// Whether [cancel] was called.
  bool get isCancelled => _cancelled.isCompleted;

  /// Completes when [cancel] is called; never completes otherwise.
  Future<void> get whenCancelled => _cancelled.future;

  /// Cancels the call. Calling it again does nothing.
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }
}

/// Sends the auth flow's HTTP calls. Inject one into the flow: the default
/// is `HttpAuthTransport`; tests use a fake.
abstract interface class AuthTransport {
  /// Sends [request] and returns the response, whatever its status.
  ///
  /// When [cancel] fires, abort the request and throw a
  /// [TransportException]. Throws a [TransportException] when no response
  /// arrives.
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  });
}

/// [path] appended to [baseUrl], keeping the base path.
///
/// `Uri.resolve` would drop it: `https://api.test/v1` resolved with
/// `/login` gives `https://api.test/login`, not `.../v1/login`.
Uri endpointUrl(Uri baseUrl, String path) {
  final base = baseUrl.path.endsWith('/')
      ? baseUrl.path.substring(0, baseUrl.path.length - 1)
      : baseUrl.path;
  return baseUrl.replace(path: '$base$path');
}
