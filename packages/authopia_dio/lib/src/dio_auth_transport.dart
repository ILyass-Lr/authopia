import 'dart:convert';

import 'package:authopia_core/authopia_core.dart';
import 'package:dio/dio.dart';

/// An [AuthTransport] on the app's own [Dio] instance.
///
/// Pass the instance the rest of the app uses: its interceptors (logging,
/// headers, certificate pinning, retries) and options (timeouts, proxy)
/// then apply to the auth calls too. The full URL comes from the auth
/// config, so the instance's `baseUrl` is not used.
///
/// Every status reaches the flow as a [TransportResponse], so 4xx and 5xx
/// go through the failure mapper instead of being thrown. Only "no
/// response" (connection errors, timeouts, cancellation) becomes a
/// [TransportException].
final class DioAuthTransport(
  /// The client to send requests with.
  final Dio dio,
) implements AuthTransport {
  /// Creates a transport on [dio].
  this;

  @override
  Future<TransportResponse> send(TransportRequest request) async {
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
    try {
      // `<String>` matters: Dio picks the response type from the type
      // argument and overrides `responseType` with it, and anything but
      // String turns a non-JSON error page into a decoding exception.
      final response = await dio.requestUri<String>(
        url,
        data: hasBody ? request.body : null,
        options: Options(
          method: request.method.name.toUpperCase(),
          headers: {'accept': 'application/json'},
          contentType: hasBody ? Headers.jsonContentType : null,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      return _toTransport(response);
    } on DioException catch (error) {
      // An interceptor may still reject a response (for example after a
      // failed token refresh); it is a response all the same.
      if (error.type == DioExceptionType.badResponse) {
        if (error.response case final response?) return _toTransport(response);
      }
      throw TransportException(error);
    }
  }

  static TransportResponse _toTransport(Response<Object?> response) =>
      TransportResponse(
        response.statusCode ?? 0,
        _decode(response.data),
        headers: {
          for (final MapEntry(:key, :value) in response.headers.map.entries)
            key.toLowerCase(): value.join(', '),
        },
      );

  static Json? _decode(Object? data) {
    switch (data) {
      case final Json json:
        return json;
      case final String text when text.trim().isNotEmpty:
        try {
          return switch (jsonDecode(text)) {
            final Json json => json,
            _ => null,
          };
        } on FormatException {
          return null;
        }
      default:
        return null;
    }
  }
}
