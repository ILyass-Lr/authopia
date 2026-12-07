import 'package:authopia_core/authopia_core.dart';
import 'package:authopia_testing/authopia_testing.dart';
import 'package:test/test.dart';

TransportRequest _request(AuthCall call, [Json body = const {}]) =>
    TransportRequest(call, HttpMethod.post, Uri.parse('https://x.test'), body);

void main() {
  test('replies are queued per endpoint and recorded', () async {
    final transport = RecordingTransport()
      ..reply(AuthCall.signIn, status: 401)
      ..reply(AuthCall.requestReset)
      ..add(const Reply(AuthCall.signIn, body: {'token': 't'}));

    expect(
      (await transport.send(_request(AuthCall.signIn, {'n': 1}))).statusCode,
      401,
    );
    expect(
      transport.pending,
      unorderedEquals([AuthCall.requestReset, AuthCall.signIn]),
    );
    final second = await transport.send(_request(AuthCall.signIn, {'n': 2}));
    expect(second.body, {'token': 't'});
    expect(transport.calls, [AuthCall.signIn, AuthCall.signIn]);
    expect(transport.bodyOf(AuthCall.signIn), {'n': 2});
    expect(transport.pending, [AuthCall.requestReset]);
  });

  test('an unscripted call throws', () {
    expect(
      RecordingTransport().send(_request(AuthCall.signUp)),
      throwsA(
        isA<UnexpectedCallError>().having(
          (e) => e.request.call,
          'call',
          AuthCall.signUp,
        ),
      ),
    );
  });

  test('offline means no response', () {
    final transport = RecordingTransport()..offline(AuthCall.signIn);
    expect(
      transport.send(_request(AuthCall.signIn)),
      throwsA(isA<TransportException>()),
    );
  });

  test('hold keeps a call pending and records its signal', () async {
    final transport = RecordingTransport();
    final pending = transport.hold(AuthCall.signIn);
    final cancel = CancelSignal();
    final sent = transport.send(_request(AuthCall.signIn), cancel: cancel);
    expect(transport.signals.single, same(cancel));
    pending.complete(const TransportResponse(204, null));
    expect((await sent).statusCode, 204);
  });
}
