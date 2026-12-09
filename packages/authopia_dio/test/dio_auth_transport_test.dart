import 'dart:async';
import 'dart:typed_data';

import 'package:authopia_core/authopia_core.dart';
import 'package:authopia_dio/authopia_dio.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

typedef _Handler = Future<ResponseBody> Function(
  RequestOptions options,
  Future<void>? cancelFuture,
);

/// Answers requests in place of the network, and records what was sent.
final class _FakeAdapter(final _Handler handler) implements HttpClientAdapter {
  final List<RequestOptions> sent = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    sent.add(options);
    return handler(options, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body, int status, [Map<String, List<String>>? h]) =>
    ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?h,
      },
    );

(DioAuthTransport, _FakeAdapter) _transport(_Handler handler, {Dio? dio}) {
  final adapter = _FakeAdapter(handler);
  final client = (dio ?? Dio())..httpClientAdapter = adapter;
  return (DioAuthTransport(client), adapter);
}

TransportRequest _request(HttpMethod method, {Json body = const {}}) =>
    TransportRequest(
      AuthCall.signIn,
      method,
      Uri.parse('https://api.test/v1/auth/login'),
      body,
    );

void main() {
  test('POST sends JSON to the full URL', () async {
    final (transport, adapter) = _transport(
      (_, _) async => _json('{"token": "t1"}', 200),
    );
    final response = await transport.send(
      _request(.post, body: {'email': 'a@b.co'}),
    );

    final sent = adapter.sent.single;
    expect(sent.method, 'POST');
    expect(sent.uri, Uri.parse('https://api.test/v1/auth/login'));
    expect(sent.data, {'email': 'a@b.co'});
    expect(sent.contentType, startsWith('application/json'));
    expect(response.statusCode, 200);
    expect(response.body, {'token': 't1'});
  });

  test("the app's baseUrl does not change the URL", () async {
    final (transport, adapter) = _transport(
      (_, _) async => _json('{}', 200),
      dio: Dio(BaseOptions(baseUrl: 'https://other.test/api')),
    );
    await transport.send(_request(.post));
    expect(adapter.sent.single.uri.host, 'api.test');
  });

  test('endpoint headers are sent', () async {
    final (transport, adapter) = _transport((_, _) async => _json('{}', 200));
    await transport.send(
      TransportRequest(
        AuthCall.resetPassword,
        .post,
        Uri.parse('https://api.test/v1/reset'),
        const {},
        headers: const {'X-Password-Reset-Token': 'r1'},
      ),
    );
    expect(adapter.sent.single.headers['X-Password-Reset-Token'], 'r1');
  });

  test('GET sends the body as query parameters', () async {
    final (transport, adapter) = _transport((_, _) async => _json('', 204));
    await transport.send(_request(.get, body: {'email': 'a@b.co', 'n': 2}));
    expect(adapter.sent.single.uri.queryParameters, {
      'email': 'a@b.co',
      'n': '2',
    });
    expect(adapter.sent.single.data, isNull);
  });

  test('error statuses are responses, not exceptions', () async {
    final (transport, _) = _transport(
      (_, _) async => _json('{"error": "EMAIL_EXISTS"}', 400, {
        'Retry-After': ['30'],
      }),
    );
    final response = await transport.send(_request(.post));
    expect(response.statusCode, 400);
    expect(response.body, {'error': 'EMAIL_EXISTS'});
    expect(response.headers['retry-after'], '30');
  });

  test('a non-JSON body is null, even with a JSON content type', () async {
    final (transport, _) = _transport(
      (_, _) async => _json('<html>Bad Gateway</html>', 502),
    );
    final response = await transport.send(_request(.post));
    expect(response.statusCode, 502);
    expect(response.body, isNull);
  });

  test("the app's interceptors run", () async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            options.headers['accept-language'] = 'fr-MA';
            handler.next(options);
          },
        ),
      );
    final (transport, adapter) = _transport(
      (_, _) async => _json('{}', 200),
      dio: dio,
    );
    await transport.send(_request(.post));
    expect(adapter.sent.single.headers['accept-language'], 'fr-MA');
  });

  test('a response an interceptor rejects is still a response', () async {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onResponse: (response, handler) => handler.reject(
            DioException.badResponse(
              statusCode: 401,
              requestOptions: response.requestOptions,
              response: response,
            ),
          ),
        ),
      );
    final (transport, _) = _transport(
      (_, _) async => _json('{"error": "expired"}', 401),
      dio: dio,
    );
    final response = await transport.send(_request(.post));
    expect(response.statusCode, 401);
    expect(response.body, {'error': 'expired'});
  });

  group('no response is a TransportException', () {
    for (final (name, error)
        in <(String, DioException Function(RequestOptions))>[
          (
            'connection error',
            (o) =>
                DioException.connectionError(requestOptions: o, reason: 'off'),
          ),
          (
            'timeout',
            (o) => DioException.receiveTimeout(
              timeout: const Duration(seconds: 1),
              requestOptions: o,
            ),
          ),
          (
            'cancellation',
            (o) =>
                DioException.requestCancelled(requestOptions: o, reason: 'x'),
          ),
        ]) {
      test(name, () {
        final (transport, _) = _transport((options, _) => throw error(options));
        expect(
          transport.send(_request(.post)),
          throwsA(isA<TransportException>()),
        );
      });
    }
  });

  group('cancellation', () {
    test('the cancel signal cancels the Dio request', () async {
      final reached = Completer<void>();
      final (transport, adapter) = _transport((options, cancelFuture) async {
        reached.complete();
        // What Dio's real adapters do: abort when the token is cancelled.
        await cancelFuture;
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'cancelled',
        );
      });
      final cancel = CancelSignal();
      final sent = transport.send(_request(.post), cancel: cancel);
      await reached.future;
      expect(adapter.sent.single.cancelToken!.isCancelled, isFalse);

      cancel.cancel();
      await expectLater(sent, throwsA(isA<TransportException>()));
      expect(adapter.sent.single.cancelToken!.isCancelled, isTrue);
    });

    test('a call that completes leaves its token alone', () async {
      final (transport, adapter) = _transport((_, _) async => _json('{}', 200));
      await transport.send(_request(.post), cancel: CancelSignal());
      expect(adapter.sent.single.cancelToken!.isCancelled, isFalse);
    });
  });

  test('drives the auth flow end to end', () async {
    final (transport, adapter) = _transport(
      (options, _) async => options.uri.path.endsWith('/login')
          ? _json('{"token": "t1"}', 200)
          : _json('', 404),
    );
    final machine = AuthMachine<String>(
      config: AuthConfig(
        signIn: const SignInConfig(identifier: .email()),
        endpoints: AuthEndpoints(
          baseUrl: Uri.parse('https://api.test/v1'),
          signIn: .post(
            '/auth/login',
            body: (r) => {'email': r.identifier.value, 'password': r.password},
            parse: (json) => json['token']! as String,
          ),
        ),
      ),
      transport: transport,
    );
    final state = await machine.dispatch(
      const .submit({'email': 'a@b.co', 'password': 'secret'}),
    );
    expect(state.step, const Authenticated('t1'));
    expect(adapter.sent.single.data, {'email': 'a@b.co', 'password': 'secret'});
  });
}
