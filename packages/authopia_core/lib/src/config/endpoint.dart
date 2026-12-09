import 'dart:async';

import '../flow/auth_failure.dart';

/// A decoded JSON object.
typedef Json = Map<String, Object?>;

/// The HTTP method of an [Endpoint].
enum HttpMethod {
  /// GET.
  get,

  /// POST.
  post,

  /// PUT.
  put,

  /// PATCH.
  patch,

  /// DELETE.
  delete,
}

/// One call to the app's backend: where it goes and how the app's DTOs map
/// to and from JSON.
///
/// [body] turns the typed request into the JSON the backend expects
/// (usually through the app's DTO); [parse] turns the response into the
/// app's type. DTOs stay in the app:
///
/// ```dart
/// signIn: .post('/auth/login',
///     body: (r) => LoginDto(r.identifier.value, r.password).toJson(),
///     parse: SessionDto.fromJson),
/// ```
///
/// [parse] is optional. An endpoint that may return a session but has no
/// [parse] sends the user to sign-in instead of signing them in.
///
/// [body] and [headers] may be asynchronous, for values that must be looked
/// up (device information, a signature). Use [headers] for values the
/// backend expects outside the body, such as a reset token:
///
/// ```dart
/// resetPassword: .post('/auth/reset',
///     headers: (r) => {'X-Password-Reset-Token': r.resetToken!},
///     body: (r) => {'newPassword': r.password}),
/// ```
///
/// [reject] reads a *successful* response as a failure, for backends that
/// answer 2xx and put the outcome in the body:
///
/// ```dart
/// signIn: .post('/auth/login', ...,
///     reject: (json) => json['isOtpValidated'] == false
///         ? const AccountNotVerified()
///         : null),
/// ```
final class const Endpoint<Req, Res>(
  /// The HTTP method.
  final HttpMethod method,

  /// The path, starting with `/`, appended to the base URL.
  final String path, {

  /// Builds the request body from the typed request.
  required final FutureOr<Json> Function(Req request) body,

  /// Builds extra request headers from the typed request.
  final FutureOr<Map<String, String>> Function(Req request)? headers,

  /// Reads the response body.
  final Res Function(Json json)? parse,

  /// Reads a successful response as a failure, or returns `null` when it is
  /// a success. Runs before [parse].
  final AuthFailure? Function(Json json)? reject,
}) {
  /// Creates an endpoint with any method; prefer [Endpoint.post] and
  /// friends.
  this;

  /// A POST endpoint.
  const new post(
    String path, {
    required FutureOr<Json> Function(Req request) body,
    FutureOr<Map<String, String>> Function(Req request)? headers,
    Res Function(Json json)? parse,
    AuthFailure? Function(Json json)? reject,
  }) : this(
         HttpMethod.post,
         path,
         body: body,
         headers: headers,
         parse: parse,
         reject: reject,
       );

  /// A PUT endpoint.
  const new put(
    String path, {
    required FutureOr<Json> Function(Req request) body,
    FutureOr<Map<String, String>> Function(Req request)? headers,
    Res Function(Json json)? parse,
    AuthFailure? Function(Json json)? reject,
  }) : this(
         HttpMethod.put,
         path,
         body: body,
         headers: headers,
         parse: parse,
         reject: reject,
       );

  /// A PATCH endpoint.
  const new patch(
    String path, {
    required FutureOr<Json> Function(Req request) body,
    FutureOr<Map<String, String>> Function(Req request)? headers,
    Res Function(Json json)? parse,
    AuthFailure? Function(Json json)? reject,
  }) : this(
         HttpMethod.patch,
         path,
         body: body,
         headers: headers,
         parse: parse,
         reject: reject,
       );

  @override
  String toString() => 'Endpoint(${method.name.toUpperCase()} $path)';
}

/// A second-factor challenge found in a sign-in response.
final class const Challenge(
  /// The id the verify call must send back.
  final String id, {

  /// Where the code went, as the server describes it (often masked, such
  /// as `+212 6•• •• •• 78`). Shown to the user.
  final String? target,
}) {
  /// Creates a challenge.
  this;
}

/// Reads a sign-in response as a [Challenge], or returns `null` when the
/// response is a session.
typedef ChallengeParser = Challenge? Function(Json json);
