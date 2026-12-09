import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/endpoint.dart';
import 'auth_transport.dart';

/// Supplies headers for each request, such as an API key or
/// `Accept-Language`. Called before every request, so values can change.
typedef HeaderProvider = FutureOr<Map<String, String>> Function();

/// The default [AuthTransport], on `package:http`.
///
/// Sends JSON for POST/PUT/PATCH and query parameters for GET/DELETE.
/// Connection errors and timeouts become [TransportException]s.
final class HttpAuthTransport({
  http.Client? client,

  /// Extra headers for every request.
  final HeaderProvider? headers,

  /// How long to wait for a response.
  final Duration timeout = const Duration(seconds: 30),
}) implements AuthTransport {
  /// Creates a transport. Without [client], it makes its own; [close]
  /// closes whichever it uses.
  this;

  final http.Client _client = client ?? http.Client();

  @override
  Future<TransportResponse> send(
    TransportRequest request, {
    CancelSignal? cancel,
  }) async {
    final extraHeaders = await headers?.call() ?? const <String, String>{};
    final hasBody = switch (request.method) {
      HttpMethod.post || HttpMethod.put || HttpMethod.patch => true,
      HttpMethod.get || HttpMethod.delete => false,
    };
    final url = hasBody
        ? request.url
        : request.url.replace(
            queryParameters: {
              ...request.url.queryParameters,
              for (final MapEntry(:key, :value) in request.body.entries)
                if (value != null) key: '$value',
            },
          );
    final httpRequest =
        http.AbortableRequest(
            request.method.name.toUpperCase(),
            url,
            abortTrigger: cancel?.whenCancelled,
          )
          ..headers.addAll({
            'accept': 'application/json',
            if (hasBody) 'content-type': 'application/json; charset=utf-8',
            ...extraHeaders,
            // The endpoint's own headers win over app-wide ones.
            ...request.headers,
          });
    if (hasBody) httpRequest.body = jsonEncode(request.body);

    try {
      final streamed = await _client.send(httpRequest).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      return TransportResponse(
        response.statusCode,
        _decode(response.body),
        headers: {
          for (final MapEntry(:key, :value) in response.headers.entries)
            key.toLowerCase(): value,
        },
      );
    } on http.ClientException catch (error) {
      // Includes RequestAbortedException, when [cancel] fires.
      throw TransportException(error);
    } on TimeoutException catch (error) {
      throw TransportException(error);
    }
  }

  /// Closes the underlying client.
  void close() => _client.close();

  static Json? _decode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return switch (jsonDecode(body)) {
        final Json json => json,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
