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
final class const Endpoint<Req, Res>(
  /// The HTTP method.
  final HttpMethod method,

  /// The path, starting with `/`, appended to the base URL.
  final String path, {

  /// Builds the request body from the typed request.
  required final Json Function(Req request) body,

  /// Reads the response body.
  final Res Function(Json json)? parse,
}) {
  /// Creates an endpoint with any method; prefer [Endpoint.post] and
  /// friends.
  this;

  /// A POST endpoint.
  const new post(
    String path, {
    required Json Function(Req request) body,
    Res Function(Json json)? parse,
  }) : this(HttpMethod.post, path, body: body, parse: parse);

  /// A PUT endpoint.
  const new put(
    String path, {
    required Json Function(Req request) body,
    Res Function(Json json)? parse,
  }) : this(HttpMethod.put, path, body: body, parse: parse);

  /// A PATCH endpoint.
  const new patch(
    String path, {
    required Json Function(Req request) body,
    Res Function(Json json)? parse,
  }) : this(HttpMethod.patch, path, body: body, parse: parse);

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
