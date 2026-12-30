/// Formats a compact, user-friendly timezone label for [dateTime] based on the
/// device's active local timezone (e.g. `WIB (UTC+7)`, `JST (UTC+9)`,
/// `IST (UTC+5:30)`, or `UTC+7` when the platform returns a long/numeric name).
String formatTimeZoneLabel(DateTime dateTime) {
  final local = dateTime.toLocal();
  return formatTimeZoneParts(
    timeZoneName: local.timeZoneName,
    offset: local.timeZoneOffset,
  );
}

String formatTimeZoneParts({
  required String timeZoneName,
  required Duration offset,
}) {
  final totalMinutes = offset.inMinutes;
  final sign = totalMinutes < 0 ? '-' : '+';
  final absMinutes = totalMinutes.abs();
  final hours = absMinutes ~/ 60;
  final minutes = absMinutes % 60;

  final offsetLabel = minutes == 0
      ? 'UTC$sign$hours'
      : 'UTC$sign$hours:${minutes.toString().padLeft(2, '0')}';

  final trimmedName = timeZoneName.trim();
  if (trimmedName.toUpperCase() == 'UTC' && totalMinutes == 0) {
    return 'UTC';
  }

  final isShortAbbreviation = RegExp(r'^[A-Za-z]{2,6}$').hasMatch(trimmedName);
  if (isShortAbbreviation && trimmedName.toUpperCase() != 'UTC') {
    return '$trimmedName ($offsetLabel)';
  }

  return offsetLabel;
}
