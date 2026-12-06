// The fixed-width ISO 8601 shapes date and time fields store. Fixed width
// means two values of the same kind sort chronologically as plain strings,
// which is what every ordering rule relies on. No time zone: these are the
// local wall-clock values the user picked.

/// The ISO 8601 shapes a date or time field can hold.
enum IsoKind {
  /// `YYYY-MM-DD`, a real calendar date.
  date,

  /// `HH:MM`, 24-hour.
  time,

  /// `YYYY-MM-DDTHH:MM`.
  dateTime,
}

/// The shape of a date: `YYYY-MM-DD`, ASCII digits only.
///
/// Matches the shape only, so `2026-02-30` passes here and is rejected by
/// [_isDate]. The groups capture the year, month and day so [_isDate] can
/// check that the date exists.
final _date = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// A 24-hour time: `HH:MM` with hours `00`–`23` and minutes `00`–`59`.
///
/// The group only keeps the `|` to the hour part (`0x`/`1x` or `20`–`23`);
/// nothing reads its captured text. No seconds, matching what time pickers
/// produce.
final _time = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');

/// The kind of [value], or `null` if it is none of the [IsoKind] shapes
/// (including impossible dates such as `2026-02-30`).
IsoKind? isoKindOf(String value) {
  final t = value.indexOf('T');
  if (t == -1) {
    if (_isDate(value)) return IsoKind.date;
    if (_time.hasMatch(value)) return IsoKind.time;
    return null;
  }
  return _isDate(value.substring(0, t)) &&
          _time.hasMatch(value.substring(t + 1))
      ? IsoKind.dateTime
      : null;
}

/// Whether [value] is a `YYYY-MM-DD` date that exists on the calendar.
///
/// Rejects impossible dates such as `2026-02-30` or `2026-13-01`, and
/// accepts February 29 only in leap years. Uses UTC so daylight-saving
/// transitions cannot shift the day.
bool _isDate(String value) {
  final match = _date.firstMatch(value);
  if (match == null) return false;
  final [year, month, day] = [
    for (var i = 1; i <= 3; i++) int.parse(match[i]!),
  ];
  // DateTime normalizes overflow (Feb 30 -> Mar 2), so a round trip that
  // changes any part means the date does not exist.
  final date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day;
}

/// [n] left-padded with zeros to [width] digits, which keeps every part of
/// the ISO string fixed-width (`4` → `04`, year `987` → `0987`).
String _pad(int n, [int width = 2]) => n.toString().padLeft(width, '0');

/// [time] as `YYYY-MM-DD`.
String isoDate(DateTime time) =>
    '${_pad(time.year, 4)}-${_pad(time.month)}-${_pad(time.day)}';

/// [time] as `YYYY-MM-DDTHH:MM`.
String isoDateTime(DateTime time) =>
    '${isoDate(time)}T${_pad(time.hour)}:${_pad(time.minute)}';
