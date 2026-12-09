import 'dart:async';
import 'dart:convert';

import 'package:authopia_core/authopia_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

TransportRequest _request(HttpMethod method, {Json body = const {}}) =>
    TransportRequest(
      AuthCall.signIn,
      method,
      Uri.parse('https://api.test/v1/auth/login'),
      body,
    );

void main() {
  group('endpointUrl keeps the base path', () {
    for (final base in ['https://api.test/v1', 'https://api.test/v1/']) {
      test(base, () {
        expect(
          endpointUrl(Uri.parse(base), '/auth/login'),
          Uri.parse('https://api.test/v1/auth/login'),
        );
      });
    }

    test('without a base path', () {
      expect(
        endpointUrl(Uri.parse('https://api.test'), '/login'),
        Uri.parse('https://api.test/login'),
      );
    });
  });

  test('POST sends JSON with headers', () async {
    late http.Request sent;
    final transport = HttpAuthTransport(
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"token": "t1"}', 200);
      }),
      headers: () => {'accept-language': 'fr-MA', 'x-api-key': 'k'},
    );
    final response = await transport.send(
      _request(.post, body: {'email': 'a@b.co', 'remember': true}),
    );

    expect(sent.method, 'POST');
    expect(sent.url, Uri.parse('https://api.test/v1/auth/login'));
    expect(jsonDecode(sent.body), {'email': 'a@b.co', 'remember': true});
    expect(sent.headers['content-type'], startsWith('application/json'));
    expect(sent.headers['accept'], 'application/json');
    expect(sent.headers['accept-language'], 'fr-MA');
    expect(sent.headers['x-api-key'], 'k');
    expect(response.statusCode, 200);
    expect(response.body, {'token': 't1'});
  });

  test('endpoint headers win over app-wide ones', () async {
    late http.Request sent;
    final transport = HttpAuthTransport(
      client: MockClient((request) async {
        sent = request;
        return http.Response('{}', 200);
      }),
      headers: () => {'x-token': 'app-wide', 'x-app': 'yalla'},
    );
    await transport.send(
      TransportRequest(
        AuthCall.resetPassword,
        .post,
        Uri.parse('https://api.test/reset'),
        const {},
        headers: const {'x-token': 'endpoint'},
      ),
    );
    expect(sent.headers['x-token'], 'endpoint');
    expect(sent.headers['x-app'], 'yalla');
  });

  test('GET sends the body as query parameters', () async {
    late http.Request sent;
    final transport = HttpAuthTransport(
      client: MockClient((request) async {
        sent = request;
        return http.Response('', 204);
      }),
    );
    await transport.send(
      _request(.get, body: {'email': 'a@b.co', 'n': 2, 'skip': null}),
    );
    expect(sent.method, 'GET');
    expect(sent.url.queryParameters, {'email': 'a@b.co', 'n': '2'});
    expect(sent.body, isEmpty);
  });

  group('response bodies', () {
    Future<Json?> bodyOf(String raw) async {
      final transport = HttpAuthTransport(
        client: MockClient((_) async => http.Response(raw, 400)),
      );
      return (await transport.send(_request(.post))).body;
    }

    test('a JSON object is decoded', () async {
      expect(await bodyOf('{"error": "EMAIL_EXISTS"}'), {
        'error': 'EMAIL_EXISTS',
      });
    });

    test('anything else is null', () async {
      expect(await bodyOf(''), isNull);
      expect(await bodyOf('[1, 2]'), isNull);
      expect(await bodyOf('<html>Bad Gateway</html>'), isNull);
    });
  });

  test('response headers are available, lowercased', () async {
    final transport = HttpAuthTransport(
      client: MockClient(
        (_) async => http.Response('', 429, headers: {'Retry-After': '30'}),
      ),
    );
    final response = await transport.send(_request(.post));
    expect(response.headers['retry-after'], '30');
  });

  group('cancellation', () {
    test('the cancel signal is the abort trigger', () async {
      final client = _CapturingClient();
      final transport = HttpAuthTransport(client: client);
      final cancel = CancelSignal();
      await transport.send(_request(.post), cancel: cancel);

      final sent = client.requests.single;
      expect(sent, isA<http.Abortable>());
      final trigger = (sent as http.Abortable).abortTrigger!;
      var fired = false;
      unawaited(trigger.then((_) => fired = true));
      cancel.cancel();
      await Future<void>.delayed(Duration.zero);
      expect(fired, isTrue);
    });

    test('an aborted request is a TransportException', () async {
      final transport = HttpAuthTransport(
        client: MockClient(
          (request) => throw http.RequestAbortedException(request.url),
        ),
      );
      expect(
        transport.send(_request(.post), cancel: CancelSignal()..cancel()),
        throwsA(isA<TransportException>()),
      );
    });
  });

  group('no response is a TransportException', () {
    test('connection error', () async {
      final transport = HttpAuthTransport(
        client: MockClient((_) => throw http.ClientException('offline')),
      );
      expect(
        transport.send(_request(.post)),
        throwsA(isA<TransportException>()),
      );
    });

    test('timeout', () async {
      final never = Completer<http.Response>();
      final transport = HttpAuthTransport(
        client: MockClient((_) => never.future),
        timeout: const Duration(milliseconds: 10),
      );
      expect(
        transport.send(_request(.post)),
        throwsA(isA<TransportException>()),
      );
    });
  });
}

/// Records the requests as sent, abort trigger included.
final class _CapturingClient extends http.BaseClient {
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
  }
}
