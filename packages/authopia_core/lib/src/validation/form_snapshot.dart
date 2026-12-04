/// A read-only view of every field value in a form, keyed by field name.
///
/// Rules receive it so cross-field checks (confirm password) work the same
/// way as single-field ones. All values are strings; a checkbox is `'true'`
/// or `'false'`.
extension type const FormSnapshot(Map<String, String> _values) {
  /// A snapshot with no fields, for checking a value on its own.
  static const empty = FormSnapshot({});

  /// The value of [field], or `null` if the form has no such field.
  String? operator [](String field) => _values[field];

  /// The names of all fields in the form.
  Iterable<String> get fields => _values.keys;
}
